// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// La mesure d'audience de la montre (#456, serveur coprofirst#3195) : sa classe, son porteur,
// la porte que l'iPhone lui donne à la liaison, et un refus qui n'efface pas la liaison.

@MainActor
struct MesureDeLaMontreTests {
    private let adresse = URL(string: "https://tilleuls.test")!

    private func liaison(mesure: Bool) -> LiaisonGardee {
        LiaisonGardee(
            adresse: adresse, residence: "Les Tilleuls", jeton: "jeton-montre",
            expireLe: .now.addingTimeInterval(86_400), mesure: mesure)
    }

    /// La montre reliée, son coffre, et ce qu'elle envoie.
    private func montre(mesure: Bool, serveur: ServeurDeLaMesure) -> (LiaisonDeLaMontre, LiaisonEnMemoire) {
        let coffre = LiaisonEnMemoire(liaison(mesure: mesure))
        let montre = LiaisonDeLaMontre(
            coffre: coffre, active: true, audience: ServiceAudienceDeLaMontre(transport: serveur))
        return (montre, coffre)
    }

    @Test func laMontreSeDeclareAppleWatch() {
        #expect(MesureAudience.deLaMontre(service: nil).appareil == .appleWatch)
        #expect(montre(mesure: true, serveur: ServeurDeLaMesure()).0.audience.appareil == .appleWatch)
    }

    /// Le lot part à la collecte de la résidence reliée, avec le jeton de la montre en porteur,
    /// le canal de l'app, la classe `apple_watch` et le chemin de la cloche sur le site.
    @Test func laMontreEnvoieSaClocheAvecSonJeton() async throws {
        let serveur = ServeurDeLaMesure()
        let (montre, _) = montre(mesure: true, serveur: serveur)
        montre.audience.noter(CheminDuSite.notifications)
        await montre.audience.vider()
        let recue = try #require(serveur.recues.first)
        #expect(serveur.recues.count == 1)
        #expect(recue.operation == "post_telemetry_collect")
        #expect(recue.chemin == "/telemetry/collect")
        #expect(recue.base.hasPrefix("https://tilleuls.test/api"), "sous `/api`, sur l'hôte de la liaison")
        #expect(recue.autorisation == "Bearer jeton-montre")
        #expect(recue.lot?["canal"] as? String == "ios")
        #expect(recue.lot?["appareil"] as? String == "apple_watch")
        #expect(recue.pages == ["/notifications"])
    }

    /// L'iPhone n'a pas permis la mesure (version sous 2.19.0, refus du compte, refus inconnu) :
    /// rien ne part.
    @Test func sansLaPermissionDeLIPhoneRienNePart() async {
        let serveur = ServeurDeLaMesure()
        let (montre, _) = montre(mesure: false, serveur: serveur)
        montre.audience.noter(CheminDuSite.notifications)
        await montre.audience.vider()
        #expect(serveur.recues.isEmpty)
    }

    /// Une liaison gardée avant #456 n'a pas le drapeau : elle se relit, fermée.
    @Test func uneLiaisonGardeeAvantSeLitFermee() throws {
        var objet = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(liaison(mesure: true))) as? [String: Any])
        objet["mesure"] = nil
        let lue = try JSONDecoder().decode(LiaisonGardee.self, from: JSONSerialization.data(withJSONObject: objet))
        #expect(!lue.mesure)
        #expect(lue.jeton == "jeton-montre", "la liaison elle-même ne se perd pas")
    }

    /// Un refus de la mesure (401 d'un jeton retiré, 403) reste à la mesure : la liaison ne
    /// s'efface pas pour une page vue — seule la lecture de la cloche le fait (`JetonRefuse`).
    @Test(arguments: [401, 403])
    func unRefusDeLaMesureNEffacePasLaLiaison(statut: Int) async {
        let serveur = ServeurDeLaMesure(statut: .init(code: statut))
        let (montre, coffre) = montre(mesure: true, serveur: serveur)
        montre.audience.noter(CheminDuSite.notifications)
        await montre.audience.vider()
        #expect(serveur.recues.count == 1)
        #expect(coffre.lire() != nil)
        #expect(montre.etat != .nonReliee)
    }

    /// Plus reliée : ce qui n'est pas parti se jette, rien ne part sans liaison.
    @Test func plusRelieeLaMontreJetteSaFile() async {
        let serveur = ServeurDeLaMesure()
        let (montre, _) = montre(mesure: true, serveur: serveur)
        montre.audience.noter(CheminDuSite.notifications)
        montre.jetonRefuse()
        await montre.audience.vider()
        montre.audience.noter(CheminDuSite.notifications)
        await montre.audience.vider()
        #expect(serveur.recues.isEmpty)
    }
}
