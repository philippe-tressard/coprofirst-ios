// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation
import UserNotifications

/// Les notifications push de l'app (#17, lot P3 de la spec push de coprofirst) :
///
/// - l'autorisation se DEMANDE au bon moment — jamais au lancement, toujours après un
///   geste de l'utilisateur dans la cloche (`OffrePush`) ;
/// - l'appareil s'ENREGISTRE à chaque ouverture d'une résidence (POST /appareils, qui
///   rafraîchit `vu_le` : 60 jours sans ouverture, l'installation le purge) — si le relais
///   est allumé et si elle ne fait sonner que l'alerte d'une actualité urgente (`RelaisPush`,
///   #283) ; sinon ni offre ni enregistrement ;
/// - il se RETIRE à la déconnexion (DELETE /appareils/{abonnement}), avant elle ;
/// - il y laisse un jeton de LECTURE à l'extension de notification (`CoffreDAvertissement`, #809),
///   qui lit l'alerte et l'affiche en entier, application fermée ;
/// - une notification touchée OUVRE ce dont parle l'alerte, ou la cloche de sa résidence, retrouvée
///   par son seul abonnement : la charge d'Apple ne dit rien, l'appareil a lu le reste par l'API.
///
/// Rien de ce qui passe ici ne s'écrit dans un journal : ni le jeton, ni l'abonnement.
@MainActor @Observable
final class NotificationsPush {
    private(set) var autorisation = AutorisationPush.inconnue
    private(set) var offreReporteeLe: Date?
    @ObservationIgnored let centre: any CentreNotifications
    @ObservationIgnored let abonnements: AbonnementsPush
    @ObservationIgnored let avertissements: CoffreDAvertissement
    @ObservationIgnored private let reglages: UserDefaults
    @ObservationIgnored private let environnement: EnvironnementAPNs
    @ObservationIgnored private let relais: RelaisPush
    @ObservationIgnored private weak var parcours: Parcours?
    @ObservationIgnored private var jeton: JetonAPNs?
    /// Les hôtes où le jeton courant est enregistré depuis le lancement : une fois chacun.
    @ObservationIgnored private var enregistres: Set<String> = []
    /// Une notification touchée avant que l'app soit prête (lancement à froid).
    @ObservationIgnored private var toucheeEnAttente: AlerteTouchee?

    /// Après « Plus tard », l'offre se tait ce nombre de jours.
    static let reportJours = 14
    private static let cleReport = "push-offre-reportee"

    init(
        centre: any CentreNotifications, reglages: UserDefaults = .standard,
        environnement: EnvironnementAPNs = .courant, relais: RelaisPush = .courant,
        avertissements: CoffreDAvertissement = .init()
    ) {
        self.avertissements = avertissements
        self.centre = centre
        self.relais = relais
        self.reglages = reglages
        self.environnement = environnement
        abonnements = AbonnementsPush(reglages: reglages)
        #if DEBUG
        if let simule = centre as? CentreSimule {
            simule.jetonRecu = { [weak self] octets in Task { await self?.jetonRecu(octets) } }
        }
        #endif
    }

    /// Branche les notifications sur le parcours, une fois l'app prête.
    func attacher(_ parcours: Parcours) async {
        self.parcours = parcours
        offreReporteeLe = reglages.object(forKey: Self.cleReport) as? Date
        await lireAutorisation()
        await parcours.abonner(self)
        if let alerte = toucheeEnAttente {
            toucheeEnAttente = nil
            touchee(alerte)
        }
    }

    func lireAutorisation() async {
        autorisation = await centre.autorisation()
    }

    // MARK: - L'autorisation, au bon moment

    /// L'offre s'affiche : le relais sert la résidence ouverte, autorisation jamais
    /// demandée, et pas de « Plus tard » récent.
    var offreDue: Bool {
        guard relais.sert(parcours?.ouverte), autorisation == .nonDemandee else { return false }
        guard let reportee = offreReporteeLe else { return true }
        return Date.now.timeIntervalSince(reportee) > Double(Self.reportJours) * 86_400
    }

    /// « Activer » : l'alerte système, puis le jeton si elle est acceptée.
    func activer() async {
        let accordee = await centre.demander()
        await lireAutorisation()
        if accordee { centre.inscrire() }
    }

    func reporter() {
        offreReporteeLe = .now
        reglages.set(offreReporteeLe, forKey: Self.cleReport)
    }

    // MARK: - L'appareil auprès de chaque résidence

    /// iOS a donné le jeton (`DelegueApp`) : il s'enregistre auprès de la résidence ouverte.
    func jetonRecu(_ octets: Data) async {
        let neuf = JetonAPNs(octets)
        if neuf != jeton {
            jeton = neuf
            enregistres = []
        }
        if let ouverte = parcours?.ouverte { await enregistrer(ouverte) }
    }

    /// Une résidence s'ouvre, sa session en main : l'appareil s'y enregistre — si
    /// l'utilisateur a autorisé les notifications et que le relais la sert ; sinon rien ne part.
    func residenceOuverte(_ installation: Installation) async {
        await lireAutorisation()
        guard autorisation == .accordee else { return }
        guard relais.sert(installation) else { return }
        await enregistrer(installation)
        // iOS redonne le jeton à chaque inscription (et le nouveau s'il a changé).
        centre.inscrire()
    }

    private func enregistrer(_ installation: Installation) async {
        guard relais.sert(installation), let jeton, let service = parcours?.service.serviceAppareils,
            !enregistres.contains(installation.hote)
        else { return }
        enregistres.insert(installation.hote)
        let appareil = AppareilPush(
            jeton: jeton, environnement: environnement, abonnement: abonnements.abonnement(pour: installation))
        do {
            try await service.enregistrerAppareil(appareil, dans: installation)
        } catch {
            // La cloche reste le chemin de l'information (N9) : on réessaiera à la
            // prochaine ouverture. Rien ne se journalise.
            enregistres.remove(installation.hote)
            return
        }
        await prendreLeJetonDeLecture(appareil.abonnement, installation)
    }

    /// Le jeton par lequel l'extension lira l'alerte. Refusé ou en échec, la bannière garde sa phrase
    /// neutre ; un appareil retiré pendant la demande n'en laisse aucun.
    private func prendreLeJetonDeLecture(_ abonnement: String, _ installation: Installation) async {
        guard let fiche = try? await parcours?.service.serviceAppareils?.jetonDeLecture(abonnement, dans: installation),
            abonnements.existant(pour: installation) == abonnement
        else { return }
        avertissements.ranger(fiche, abonnement: abonnement)
    }

    /// Avant la déconnexion : l'appareil se retire, l'abonnement et le jeton de lecture s'oublient, les
    /// notifications affichées de cette résidence partent de l'écran — même si le
    /// serveur ne répond pas (l'installation le purgera, et une notification qui
    /// arriverait encore ne mène plus à rien).
    func retirer(_ installation: Installation) async {
        guard let abonnement = oublier(installation) else { return }
        try? await parcours?.service.serviceAppareils?.retirerAppareil(abonnement, dans: installation)
    }

    /// La part de l'appareil : ce qu'il garde de cette résidence, et ce qu'il en affiche. Rend l'abonnement oublié.
    @discardableResult
    private func oublier(_ installation: Installation) -> String? {
        enregistres.remove(installation.hote)
        avertissements.oublier(hote: installation.hote)
        guard let abonnement = abonnements.existant(pour: installation) else { return nil }
        abonnements.oublier(installation)
        centre.effacerLesAffichees(abonnement)
        return abonnement
    }

    // MARK: - La notification reçue, touchée

    /// Une notification touchée : ce dont parle l'alerte lue par l'extension (#809), sinon la cloche de
    /// SA résidence, par la porte commune aux liens (`Parcours.suivre`).
    /// Un abonnement inconnu (résidence quittée) n'ouvre rien.
    func touchee(_ alerte: AlerteTouchee?) {
        guard let alerte else { return }
        guard let parcours else {
            toucheeEnAttente = alerte
            return
        }
        guard let installation = installation(de: alerte.abonnement) else { return }
        let destination = Destination.duLien(alerte.lien, dans: installation)
        relire(installation, lue: destination == nil ? nil : alerte.notification)
        // Jamais de découverte sur une sollicitation : l'abonnement nomme une résidence connue.
        parcours.suivreDeDehors(
            destination ?? Destination(adresse: installation.adresse, ecran: .notifications), decouvrir: false)
    }

    /// Une notification arrivée app ouverte : pour la résidence à l'écran, la cloche se
    /// relit et s'anime, sans bannière ; pour une autre, la bannière d'iOS.
    func presentation(abonnement: String?) -> UNNotificationPresentationOptions {
        guard let abonnement, let installation = installation(de: abonnement) else { return [] }
        if parcours?.ouverte?.adresse == installation.adresse {
            relire(installation)
            return [.list]
        }
        return [.banner, .list, .sound]
    }

    private func installation(de abonnement: String) -> Installation? {
        guard let hote = abonnements.hote(de: abonnement) else { return nil }
        return parcours?.connues.liste.first { $0.hote == hote }
    }

    /// Relit la cloche ; `lue` : l'alerte dont le toucher vient d'ouvrir le sujet, comme dans la cloche.
    private func relire(_ installation: Installation, lue: Int? = nil) {
        guard let parcours else { return }
        Task {
            if let lue { try? await parcours.serviceNotifications.marquerLue(lue, dans: installation) }
            await CompteurNonLues.partage.relire(installation, avec: parcours.serviceNotifications)
        }
    }
}

extension NotificationsPush: AbonneSession {
    /// La résidence se ferme : l'appareil se retire (`retirer`).
    func residenceFermee(_ installation: Installation) async { await retirer(installation) }

    /// L'appareil est parti du serveur avec le compte : il n'oublie que sa part.
    func compteSupprime(_ installation: Installation) async { oublier(installation) }
}

/// Une notification touchée : l'abonnement qu'a posé le relais, et ce que l'extension a lu — rien de
/// plus si elle n'a pas pu lire.
struct AlerteTouchee: Hashable, Sendable {
    let abonnement: String
    var lien: String?
    var notification: Int?

    init(abonnement: String, lien: String? = nil, notification: Int? = nil) {
        self.abonnement = abonnement
        self.lien = lien
        self.notification = notification
    }

    init?(_ charge: [AnyHashable: Any]) {
        guard let abonnement = charge[BanniereDetaillee.cleAbonnement] as? String else { return nil }
        self.init(
            abonnement: abonnement, lien: charge[BanniereDetaillee.cleLien] as? String,
            notification: charge[BanniereDetaillee.cleNotification] as? Int)
    }
}
