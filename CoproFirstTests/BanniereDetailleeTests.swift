// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
import UserNotifications

@testable import CoproFirst

// La bannière détaillée (#809) : ce que l'extension lit, ce qu'elle affiche, ce qu'elle garde.
// L'extension elle-même ne joue pas au simulateur (`simctl push` ne la réveille pas) : tout ce
// qu'elle décide est ici.

private let hote = URL(string: "https://tilleuls.test")!

private func fiche(_ adresse: URL = hote, jeton: String = "lecture") -> FicheDAvertissement {
    FicheDAvertissement(adresse: adresse, jeton: JetonMasque(jeton), expireLe: .now + 3600)
}

private let alerteServie = #"""
    {"notification_id": 7, "titre": "⚡ Coupure d'eau", "etiquettes": [{"texte": "Urgent", "teinte": "badge-red"},
     {"texte": "Bât. A", "teinte": "badge-gray"}], "extrait": "De 9 h à midi.", "urgente": true, "lien": "/tickets/41"}
    """#

/// La charge du relais, telle que coprofirst v4.42.0 l'envoie.
private func recu() -> UNMutableNotificationContent {
    let contenu = UNMutableNotificationContent()
    contenu.title = "CoproFirst"
    contenu.body = "Vous avez une nouvelle notification."
    contenu.sound = .default
    contenu.interruptionLevel = .timeSensitive
    contenu.userInfo = ["a": "abonnement"]
    return contenu
}

// MARK: - Lire

private final class ServeurDAvertissement: ClientTransport, @unchecked Sendable {
    let statut: HTTPResponse.Status
    private(set) var recue: HTTPRequest?
    private(set) var base: URL?
    init(_ statut: HTTPResponse.Status = .ok) { self.statut = statut }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        (recue, base) = (request, baseURL)
        var reponse = HTTPResponse(status: statut)
        reponse.headerFields[.contentType] = "application/json"
        return (reponse, HTTPBody(statut == .ok ? alerteServie : #"{"detail": "Jeton inconnu"}"#))
    }
}

@Test func lAlerteSeLitParLeSeulJetonDeLecture() async throws {
    let serveur = ServeurDAvertissement()
    let lue = try #require(await BanniereDetaillee.lire(fiche(), transport: serveur))
    #expect(serveur.recue?.headerFields[.authorization] == "Bearer lecture")
    #expect(serveur.recue?.path == "/api/appareils/avertissement" || serveur.recue?.path == "/appareils/avertissement")
    #expect(serveur.base?.host() == "tilleuls.test", "le jeton ne part que chez son hôte")
    #expect(lue.titre == "⚡ Coupure d'eau" && lue.texte == "De 9 h à midi.")
    #expect(lue.pastilles == ["Urgent", "Bât. A"] && lue.lien == "/tickets/41" && lue.notification == 7)
}

@Test(arguments: [HTTPResponse.Status.unauthorized, .notFound, .internalServerError])
func unRefusNeDonneRien(statut: HTTPResponse.Status) async {
    #expect(await BanniereDetaillee.lire(fiche(), transport: ServeurDAvertissement(statut)) == nil)
}

// MARK: - Afficher

private let banniere = BanniereDetaillee(
    notification: 7, titre: "⚡ Coupure d'eau", pastilles: ["Urgent", "Bât. A"], texte: "De 9 h à midi.",
    lien: "/tickets/41")

@Test func leTitreLesPastillesPuisLeTexte() throws {
    let contenu = banniere.habiller(recu())
    #expect(contenu.title == "⚡ Coupure d'eau", "pas « CoproFirst » en titre : iOS nomme déjà l'app")
    #expect(contenu.subtitle == "Urgent" + Separateur.point + "Bât. A")
    #expect(contenu.body == "De 9 h à midi.")
    // Rien ne sonne de plus que ce qu'a décidé la résidence.
    #expect(contenu.interruptionLevel == .timeSensitive && contenu.sound == .default)
    #expect(contenu.categoryIdentifier == BanniereDetaillee.categorie, "aperçus masqués : la phrase neutre")
    let touchee = try #require(AlerteTouchee(contenu.userInfo))
    #expect(touchee == AlerteTouchee(abonnement: "abonnement", lien: "/tickets/41", notification: 7))
}

@Test func uneNotificationNonLueGardeSonSeulAbonnement() {
    #expect(AlerteTouchee(recu().userInfo) == AlerteTouchee(abonnement: "abonnement"))
    #expect(AlerteTouchee([:]) == nil)
}

/// iOS ne reçoit la notification qu'une fois : la lecture arrivée après la fin du temps se perd.
@Test func laNotificationSeRemetUneSeuleFois() {
    nonisolated(unsafe) var remises: [String] = []
    let remise = RemiseUnique(recu()) { remises.append($0.title) }
    remise.faire(nil)
    remise.faire(banniere)
    #expect(remises == ["CoproFirst"])
}

// MARK: - Garder

@Test func leCoffreRemplaceLaFicheDeLaResidenceEtOublieLEchue() {
    let coffre = CoffreDAvertissement(CoffreEnMemoire())
    let autre = URL(string: "https://glycines.test")!
    coffre.ranger(fiche(jeton: "un"), abonnement: "a")
    coffre.ranger(fiche(autre), abonnement: "b")
    coffre.ranger(fiche(jeton: "deux"), abonnement: "c")
    #expect(coffre.fiche("a") == nil, "le serveur a retiré l'ancien jeton")
    #expect(coffre.fiche("c")?.jeton == JetonMasque("deux") && coffre.fiche("b") != nil)
    #expect(coffre.fiche("b", maintenant: .now + 7200) == nil, "échue")
    coffre.oublier(hote: "tilleuls.test")
    #expect(coffre.fiche("c") == nil && coffre.fiche("b") != nil)
}

/// Le groupe du code est celui des DROITS des deux cibles ; celui de l'app reste le premier, où la
/// session et le profil déjà gardés se relisent ; l'extension n'a que le sien.
@Test func leGroupePartageEstCeluiDesDroits() throws {
    let racine = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    func groupes(_ fichier: String) throws -> [String] {
        try String(contentsOf: racine.appending(path: fichier), encoding: .utf8).split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("- $(AppIdentifierPrefix)") }
            .map { $0.replacingOccurrences(of: "- $(AppIdentifierPrefix)", with: "GUX8KASNTG.") }
    }
    #expect(try groupes("project.yml") == ["GUX8KASNTG.fr.coprofirst.app", CoffreDAvertissement.groupe])
    #expect(try groupes("project-avertissement.yml") == [CoffreDAvertissement.groupe])
}

// MARK: - Le parcours

@MainActor
private struct AppAvecAccord {
    let push: NotificationsPush
    let parcours: Parcours
    let coffre = CoffreDAvertissement(CoffreEnMemoire())
    let residence: Installation

    init(contrat: String) async {
        let suite = UserDefaults(suiteName: "banniere-tests-\(UUID().uuidString)") ?? .standard
        var servie = ServiceSimule.residence
        servie.versionContrat = contrat
        residence = servie
        parcours = Parcours(
            service: ServiceSimule(delai: .zero),
            connues: InstallationsConnues(reglages: suite, coffre: CoffreEnMemoire()))
        push = NotificationsPush(
            centre: CentreSimule(.accordee), reglages: suite, environnement: .developpement,
            relais: .allumeAuPlancher, avertissements: coffre)
        parcours.ouvrir(servie)
        await push.attacher(parcours)
        await push.jetonRecu(CentreSimule.jeton)
    }
}

@MainActor
@Test func lAppareilEnregistreLaisseSonJetonPuisLeReprendALaDeconnexion() async throws {
    let app = await AppAvecAccord(contrat: "4.17.0")
    #expect(app.push.bannieresDetaillees)
    let abonnement = try #require(app.push.abonnements.existant(pour: app.residence))
    for _ in 0..<200 where app.coffre.fiche(abonnement) == nil { try? await Task.sleep(for: .milliseconds(10)) }
    #expect(app.coffre.fiche(abonnement)?.adresse == app.residence.adresse)
    await app.parcours.deconnecter(app.residence)
    #expect(app.coffre.fiche(abonnement) == nil, "plus rien ne lit les alertes de cette résidence")
}

@MainActor
@Test func uneResidencePlusAncienneNeSeVoitPasDemanderDeJeton() async throws {
    let app = await AppAvecAccord(contrat: "4.16.0")
    #expect(!app.push.bannieresDetaillees, "l'offre ne promet pas ce que cette résidence ne sert pas")
    let abonnement = try #require(app.push.abonnements.existant(pour: app.residence))
    try? await Task.sleep(for: .milliseconds(400))
    #expect(app.coffre.fiche(abonnement) == nil)
}

@MainActor
@Test func toucherLaBanniereOuvreCeDontElleParleSinonLaCloche() async throws {
    let app = await AppAvecAccord(contrat: "4.17.0")
    let parcours = app.parcours
    let abonnement = app.push.abonnements.abonnement(pour: app.residence)
    app.push.touchee(AlerteTouchee(abonnement: abonnement, lien: "/annuaire", notification: 7))
    #expect(!parcours.clocheOuverte)
    #expect(parcours.onglet == "annuaire" || parcours.ouverteDansPlus == "annuaire")
    app.push.touchee(AlerteTouchee(abonnement: abonnement, lien: "/profil"))
    #expect(parcours.onglet == Aiguillage.idPlus && parcours.ouverteDansPlus == "profil")
    app.push.touchee(AlerteTouchee(abonnement: abonnement, lien: "https://ailleurs.example.com/tickets/3"))
    #expect(parcours.clocheOuverte, "un lien d'un autre hôte ne mène qu'à la cloche")
}
