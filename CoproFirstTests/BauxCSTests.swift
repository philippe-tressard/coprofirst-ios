// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les baux de la résidence quittent Mes lots & accès pour l'Espace CS (#744, coprofirst#3918) :
// Mon lot ne lit plus que les baux de CE compte, conseil compris ; l'onglet Baux de l'Espace CS lit
// ceux de la résidence, avec les gestes du conseil.
// Ce qui se prouve ici, ce sont les ROUTES appelées : l'API simulée sert la même liste aux deux.

private func residence(_ contrat: VersionContrat = .plancher) -> Installation {
    Installation(
        adresse: URL(string: "https://baux.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private let lectures = ["GET /bailleur/mes-baux", "GET /bailleur/tous-les-baux", "GET /bailleur/baux-du-conseil"]

private func profil(_ statut: String?) -> ProfilResidence {
    ProfilResidence(statut: statut, roles: ["conseil_syndical"], estModerateur: true)
}

@MainActor
@Suite struct BauxDeMonLotTests {
    /// Le conseil qui loue son lot lit SES baux, par la route du bailleur, pas par celle du conseil.
    @Test func leConseilBailleurNeLitQueSesBaux() async {
        let serveur = ServeurParMethode([:])
        let etat = EtatAcces()
        await etat.charger(
            residence(), avec: ServiceAPI(transport: { _ in serveur }),
            droits: DroitsAcces(profil("copropriétaire_bailleur")))
        #expect(serveur.routes.filter(lectures.contains) == ["GET /bailleur/mes-baux"])
    }

    /// Le conseil qui n'est pas copropriétaire ne lit aucun bail dans Mon lot.
    @Test func leConseilSansLotNeLitAucunBail() async {
        let serveur = ServeurParMethode([:])
        let etat = EtatAcces()
        await etat.charger(
            residence(), avec: ServiceAPI(transport: { _ in serveur }), droits: DroitsAcces(profil(nil)))
        #expect(serveur.routes.filter(lectures.contains).isEmpty)
        #expect(!etat.onglets.map(\.id).contains("location"))
    }
}

@Suite struct BauxDeLEspaceCSTests {
    /// La route du conseil (ceux sans bailleur compris) et les lots de la résidence.
    @Test func leConseilLitTousLesBauxParSaRoute() async throws {
        let serveur = ServeurParMethode([
            "GET /bailleur/baux-du-conseil": (.ok, "[]"), "GET /lots/admin/tous": (.ok, "[]"),
        ])
        _ = try await LectureBauxCS.lire(residence(), avec: ServiceAPI(transport: { _ in serveur }))
        #expect(serveur.routes.filter(lectures.contains) == ["GET /bailleur/baux-du-conseil"])
        #expect(serveur.routes.contains("GET /lots/admin/tous"))
    }

    /// L'API simulée sert les baux du conseil et les lots, comme le serveur.
    @Test func lApiSimuleeSertLesBauxDuConseil() async throws {
        let lu = try await LectureBauxCS.lire(residence(), avec: ServiceSimule(delai: .zero))
        #expect(!lu.baux.isEmpty)
        #expect(!lu.lots.isEmpty)
    }
}
