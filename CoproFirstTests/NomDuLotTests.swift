// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// `nom_du_lot` est servi avant le contrat 4.4.0, mais il dit alors le numéro de l'acte à la place de la
// porte (coprofirst#3975) : il ne se lit qu'à partir de 4.4.0 (#783).

@Test(
    arguments: [
        ("4.3.0", "Place 490", "Bât. A / Lot 490"),
        ("4.4.0", "Place 50 (lot 490)", "Bât. A / Place 50 (lot 490)"),
    ])
func leNomDUnLotNeSeLitQuAPartirDuContrat440(contrat: String, servi: String, attendu: String) async throws {
    let lot = #"""
        [{"id": 12, "numero": "490", "type": "parking", "batiment_nom": "Bât. A", "nom_du_lot": "\#(servi)"}]
        """#
    let serveur = ServeurParMethode(["GET /lots/mes-lots": (.ok, lot), "GET /lots/admin/tous": (.ok, lot)])
    let service = ServiceAPI(transport: { _ in serveur })
    let installation = Installation(
        adresse: URL(string: "https://nom-du-lot.test")!, nom: "Résidence", aUnLogo: false, versionContrat: contrat)

    #expect(try await service.mesLots(installation).map(\.intitule) == [attendu])
    #expect(try await service.tousLesLots(installation).map(\.intitule) == [attendu])
}
