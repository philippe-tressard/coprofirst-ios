// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Contrat 4.1.0 (#761, coprofirst#3959) : un lot montre son nom courant et la désignation du règlement, dans l'ordre
// du site, quand l'installation les sert ; vide, nul ou absent : aucune ligne.

private let residence = Installation(
    adresse: URL(string: "https://nom-courant.test")!, nom: "Résidence", aUnLogo: false, versionContrat: "4.1.0")

@MainActor private func libelles(_ lot: LotDuCompte) -> [String] {
    CaracteristiquesDuLot(lot: lot).lignes.map(\.0)
}

/// Une cave et sa place, avec ou sans les champs du contrat 4.1.0.
private func cave(_ ajouts: String = "") -> String {
    #"""
    {"id": 417, "numero": "417", "type": "cave", "batiment_nom": "Bât. A", "libelle_type_complet": "Cave",
     "libelle_nature": "Cave", "numero_usage": "12", "alertes": [],
     "perimetres": [{"code": "A-SS", "libelle": "Sous-sol A", "relation": "situe_dans"}]\#(ajouts)}
    """#
}

private let servis = #", "nom_courant": "Local à vélos", "designation_reglement": "Remise""#

@Suite struct NomCourantTests {
    @MainActor
    @Test func lesDeuxLignesSuiventLaPorteCommeSurLeSite() throws {
        let lot = try #require(try FixturesAcces.lots("[\(cave(servis))]").first)
        #expect(
            libelles(lot) == [
                "Type", "Porte ou place", "Nom courant", "Désignation du règlement", "Situé dans",
            ])
        #expect(CaracteristiquesDuLot(lot: lot).lignes.map(\.1).suffix(3) == ["Local à vélos", "Remise", "Sous-sol A"])
        #expect(lot.natureLue == "Local à vélos", "la vignette du lot d'un bail, comme le site")
    }

    @MainActor
    @Test(arguments: [
        "", #", "nom_courant": null, "designation_reglement": null"#,
        #", "nom_courant": "", "designation_reglement": "  ""#,
    ])
    func sansValeurAucuneLigne(ajouts: String) throws {
        let lot = try #require(try FixturesAcces.lots("[\(cave(ajouts))]").first)
        #expect(libelles(lot) == ["Type", "Porte ou place", "Situé dans"])
        #expect(lot.natureLue == "Cave")
    }

    /// Les deux listes de lots servies, par le client généré.
    @Test func lesDeuxListesLesLisentDuCorpsServi() async throws {
        let serveur = ServeurParMethode([
            "GET /lots/mes-lots": (.ok, "[\(cave(servis))]"), "GET /lots/admin/tous": (.ok, "[\(cave(servis))]"),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        for lots in [try await service.mesLots(residence), try await service.tousLesLots(residence)] {
            #expect(lots.map(\.nomCourant) == ["Local à vélos"])
            #expect(lots.map(\.designationReglement) == ["Remise"])
        }
    }

    /// Le lot d'une fiche du conseil est imbriqué dans la réponse.
    @Test func laFicheDuLotLesLitAussi() throws {
        let lot = try #require(try FixturesFichesLot.fiche(31)).lot
        #expect(lot.designationReglement == "Appartement avec loggia")
        #expect(lot.nomCourant == nil)
        let sans = try #require(try FixturesFichesLot.fiche(15)).lot
        #expect(sans.designationReglement == nil)
    }
}
