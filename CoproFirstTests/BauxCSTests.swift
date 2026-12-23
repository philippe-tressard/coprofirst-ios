// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les baux de la résidence quittent Mes lots & accès pour l'Espace CS (#744, coprofirst#3918) :
// Mon lot ne lit plus que les baux de CE compte, conseil compris ; l'onglet Baux de l'Espace CS lit
// ceux de la résidence, avec les gestes du conseil au contrat 3.19.0, en lecture au-dessous.
// Ce qui se prouve ici, ce sont les ROUTES appelées : l'API simulée sert la même liste aux deux.

private func residence(_ contrat: VersionContrat) -> Installation {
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
    /// Le conseil qui loue son lot lit SES baux, par la route du bailleur — même quand la résidence
    /// sert la route du conseil.
    @Test func leConseilBailleurNeLitQueSesBaux() async {
        let serveur = ServeurParMethode([:])
        let etat = EtatAcces()
        await etat.charger(
            residence(.arrivants), avec: ServiceAPI(transport: { _ in serveur }),
            droits: DroitsAcces(profil("copropriétaire_bailleur")))
        #expect(serveur.routes.filter(lectures.contains) == ["GET /bailleur/mes-baux"])
    }

    /// Le conseil qui n'est pas copropriétaire ne lit aucun bail dans Mon lot.
    @Test func leConseilSansLotNeLitAucunBail() async {
        let serveur = ServeurParMethode([:])
        let etat = EtatAcces()
        await etat.charger(
            residence(.arrivants), avec: ServiceAPI(transport: { _ in serveur }), droits: DroitsAcces(profil(nil)))
        #expect(serveur.routes.filter(lectures.contains).isEmpty)
        #expect(!etat.onglets.map(\.id).contains("location"))
    }
}

@Suite struct BauxDeLEspaceCSTests {
    /// Au contrat 3.19.0 : la route du conseil (ceux sans bailleur compris), les lots de la
    /// résidence, et les gestes.
    @Test func auContratDesArrivantsLeConseilLitTousLesBauxEtLesGere() async throws {
        let serveur = ServeurParMethode([
            "GET /bailleur/baux-du-conseil": (.ok, "[]"), "GET /lots/admin/tous": (.ok, "[]"),
        ])
        let lu = try await LectureBauxCS.lire(residence(.arrivants), avec: ServiceAPI(transport: { _ in serveur }))
        #expect(lu.gestes)
        #expect(serveur.routes.filter(lectures.contains) == ["GET /bailleur/baux-du-conseil"])
        #expect(serveur.routes.contains("GET /lots/admin/tous"))
    }

    /// Au-dessous : tous les baux par la route du plancher, en lecture — ce que Mon lot montrait
    /// au conseil d'une telle résidence avant #744.
    @Test func sousLaPorteLeConseilLitTousLesBauxSansLesGerer() async throws {
        let serveur = ServeurParMethode(["GET /bailleur/tous-les-baux": (.ok, "[]")])
        let lu = try await LectureBauxCS.lire(residence(.plancher), avec: ServiceAPI(transport: { _ in serveur }))
        #expect(!lu.gestes)
        #expect(lu.lots.isEmpty)
        #expect(serveur.routes == ["GET /bailleur/tous-les-baux"])
    }

    /// L'API simulée sert les mêmes baux que le serveur à chacune des deux lectures.
    @Test func lApiSimuleeSertLesBauxDuConseil() async throws {
        let lu = try await LectureBauxCS.lire(residence(.arrivants), avec: ServiceSimule(delai: .zero))
        #expect(lu.gestes)
        #expect(!lu.baux.isEmpty)
        #expect(!lu.lots.isEmpty)
    }
}
