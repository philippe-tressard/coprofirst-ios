// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// **La mesure d'audience de l'app** (coprofirst#2726) : chaque écran vu se note sous le
/// chemin de l'écran ÉQUIVALENT du site (`CheminDuSite`), et part à son destinataire, en lot,
/// avec le canal de l'app — le tableau de bord du site mêle alors les pages vues par le site
/// et par l'app, et dit d'où elles viennent.
///
/// UNE file pour les trois cibles (#456) : l'iPhone l'envoie à la résidence ouverte, par sa
/// session (`Installation`) ; la TV d'un compte et la montre, avec le jeton de l'appareil
/// (`MemoireEcran.Appairage`, `LiaisonGardee`, coprofirst#3195). Ce qui change d'une cible à
/// l'autre est le destinataire, et la porte qu'il dit (`DestinataireAudience.mesurable`) ;
/// la file, ses lots et son rythme sont écrits ici, une fois. Ce fichier ne lit rien de
/// l'appareil : le passage en arrière-plan de l'iPhone est dans `MesureAudience+ArrierePlan`.
///
/// Le rythme est celui du site (`front/src/lib/telemetry.ts`) : la file part toutes les
/// 30 s, dès qu'elle atteint la borne du contrat (`LimitesAudience.evenementsParLot`), et
/// au passage en arrière-plan. Un appareil qui ne note qu'une page par ouverture l'envoie
/// aussitôt (`pageVueDeLAppareil`).
///
/// Rien ne se note — défaut FERMÉ — tant que le destinataire ne se dit pas mesurable : la
/// porte de chaque cible est écrite avec son destinataire, et reste fermée sur ce qu'on ne
/// sait pas. Un échec ne se dit pas et ne se rejoue pas — la mesure n'impacte jamais l'usage,
/// et un refus du serveur (401, 403) n'y touche à rien d'autre que la mesure.
///
/// Aucun identifiant d'appareil, aucun modèle : une page, l'action `view`, le canal, et la
/// classe de l'appareil (`AppareilAudience`, #229).
@MainActor
final class MesureAudience<Destinataire: DestinataireAudience> {
    /// La file part au plus tard au bout de ce délai (`FLUSH_INTERVAL` du site).
    static var intervalleParDefaut: Duration { .seconds(30) }

    /// Le destinataire courant, à jour — `nil` : rien ne se note (aucune résidence ouverte,
    /// consultation hors ligne, appareil non appairé). Posé par la cible.
    var courante: @MainActor () -> Destinataire? = { nil }

    /// Le temps d'enregistrer la réponse à la question de la mesure : rien ne se note (#858).
    var suspendue = false

    private let service: (any ServiceAudience<Destinataire>)?
    private let intervalle: Duration
    /// La classe de l'appareil, dite une fois : elle ne change pas pendant que l'app tourne.
    let appareil: AppareilAudience
    /// Les chemins notés, pas encore partis, et le destinataire à qui ils iront.
    private(set) var file: [String] = []
    private var destinataire: Destinataire?
    private var minuterie: Task<Void, Never>?

    init(
        service: (any ServiceAudience<Destinataire>)?, intervalle: Duration = intervalleParDefaut,
        appareil: AppareilAudience
    ) {
        self.service = service
        self.intervalle = intervalle
        self.appareil = appareil
    }

    /// Un écran vu : `chemin` est celui de l'écran équivalent du site.
    func noter(_ chemin: String) {
        guard !suspendue, let courant = courante() else { return }
        guard courant.mesurable else {
            if destinataire?.adresse == courant.adresse { oublier() }
            return
        }
        // Une page vide ou trop longue ferait refuser le lot entier : elle ne s'y met pas.
        guard !chemin.isEmpty, chemin.count <= LimitesAudience.page else { return }
        if let quitte = destinataire, quitte.adresse != courant.adresse, !file.isEmpty {
            // Ce qui reste du destinataire quitté part chez lui, pris AVANT la note neuve.
            let restantes = file
            file = []
            Task { await envoyer(restantes, a: quitte) }
        }
        destinataire = courant
        file.append(chemin)
        if file.count >= LimitesAudience.evenementsParLot {
            Task { await vider() }
        } else {
            armer()
        }
    }

    /// Envoie la file à son destinataire, par lots à la borne du contrat. Le refus posé entre
    /// la note et l'envoi est honoré : la file se jette.
    func vider() async {
        minuterie?.cancel()
        minuterie = nil
        guard let destinataire, !file.isEmpty else { return }
        let pages = file
        file = []
        if let actuel = courante(), actuel.adresse == destinataire.adresse, !actuel.mesurable { return }
        await envoyer(pages, a: destinataire)
    }

    /// Les pages, par lots à la borne du contrat ; un échec ne se dit ni ne se rejoue.
    private func envoyer(_ pages: [String], a destinataire: Destinataire) async {
        for debut in stride(from: 0, to: pages.count, by: LimitesAudience.evenementsParLot) {
            let lot = Array(pages[debut..<min(debut + LimitesAudience.evenementsParLot, pages.count)])
            try? await service?.envoyer(lot, appareil: appareil, a: destinataire)
        }
    }

    /// La session est close sans pouvoir rien envoyer (refusée par le serveur, appareil
    /// désappairé) : la file se jette.
    func oublier() {
        minuterie?.cancel()
        minuterie = nil
        file = []
        destinataire = nil
    }

    private func armer() {
        guard minuterie == nil else { return }
        minuterie = Task { [weak self, intervalle] in
            try? await Task.sleep(for: intervalle)
            guard !Task.isCancelled else { return }
            await self?.echeance()
        }
    }

    /// Le délai est écoulé : la minuterie se retire AVANT d'envoyer — `vider` l'annulerait,
    /// et avec elle l'envoi qu'elle porte.
    private func echeance() async {
        minuterie = nil
        await vider()
    }
}
