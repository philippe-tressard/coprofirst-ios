// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

private let ici = Installation(
    adresse: URL(string: "https://annuaire.test")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

/// Le service réel : ce qui part, ce qui revient, et la phrase d'un refus (#924).
@MainActor
@Suite struct EnvoiDeLAnnuaireTests {
    /// L'annuaire lu d'une installation qui répond `servi` à `route`.
    private func annuaire(
        _ route: String, _ servi: (HTTPResponse.Status, String)
    ) async -> (etat: EtatAnnuaireCS, serveur: ServeurParMethode) {
        let serveur = ServeurParMethode([
            "GET /admin/annuaire/cs": (.ok, FixturesAnnuaireCS.conseil),
            "GET /admin/annuaire/syndic": (.ok, FixturesAnnuaireCS.syndic),
            route: servi,
        ])
        let etat = EtatAnnuaireCS()
        await etat.charger(ServiceAPI(transport: { _ in serveur }), ici)
        return (etat, serveur)
    }

    @Test(arguments: [true, false]) func deliePartEtLInscritAussi(_ delie: Bool) async throws {
        let route = "PUT /admin/annuaire/cs"
        let (etat, serveur) = await annuaire(route, (.ok, FixturesAnnuaireCS.conseil))
        var fiche = try #require(etat.conseil.valeur?.membres.first)
        if delie { fiche.lien = .init(retire: true) }
        _ = try await etat.enregistrer(fiche, ServiceAPI(transport: { _ in serveur }), ici)
        let corps = try #require(serveur.corps(de: route))
        let objet = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
        let membres = try #require(objet["membres"] as? [[String: Any]])
        #expect(membres.count == 3, "toutes les fiches partent")
        #expect(membres[0]["lien_retire"] as? Bool == delie)
        #expect(membres[0]["user_id"] as? Int == (delie ? nil : 7))
        #expect(membres[2]["user_id"] as? Int == 9, "le lien des autres ne bouge pas")
    }

    /// La phrase du serveur arrive à l'écran, même sous le 422 que le contrat réserve à la validation.
    @Test func laPhraseDUnRefusArriveJusquALaFeuille() async throws {
        let phrase = "L'interlocuteur principal doit être un seul."
        let (etat, serveur) = await annuaire(
            "PUT /admin/annuaire/syndic", (.unprocessableContent, #"{"detail": "\#(phrase)"}"#))
        let fiche = SaisieDeFiche(
            try #require(etat.syndic.valeur?.membres.first), rapprocher: { _ in Rapprochement() },
            envoyer: { try await etat.enregistrer($0, ServiceAPI(transport: { _ in serveur }), ici) }, garder: { _ in })
        #expect(await !fiche.enregistrer())
        #expect(fiche.erreur == phrase)
    }
}
