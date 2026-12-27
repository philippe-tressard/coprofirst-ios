// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le nom d'un lot est celui que le serveur sert (`nom_du_lot`, coprofirst#3975) : le nom de la porte,
// pas le numéro de l'acte (#783).

@Test func leNomDUnLotSeLitTelQueServi() async throws {
    let lot = #"""
        [{"id": 12, "numero": "490", "type": "parking", "batiment_nom": "Bât. A", "nom_du_lot": "Place 50 (lot 490)"}]
        """#
    let serveur = ServeurParMethode(["GET /lots/mes-lots": (.ok, lot), "GET /lots/admin/tous": (.ok, lot)])
    let service = ServiceAPI(transport: { _ in serveur })
    let installation = Installation(
        adresse: URL(string: "https://nom-du-lot.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)

    #expect(try await service.mesLots(installation).map(\.intitule) == ["Bât. A / Place 50 (lot 490)"])
    #expect(try await service.tousLesLots(installation).map(\.intitule) == ["Bât. A / Place 50 (lot 490)"])
}
