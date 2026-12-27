// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// (#840) L'entrée « Départs » n'existe qu'à partir du contrat qui ferme les comptes.
@Test(arguments: [("4.28.0", false), ("4.29.0", false), ("4.30.0", true)])
func lesDepartsDemandentLeContratQuiFermeLesComptes(contrat: String, offerts: Bool) throws {
    let adresse = try #require(URL(string: "https://residence.example.com"))
    let installation = try #require(
        Installation(adresse: adresse, config: ["site_nom": "Les Tilleuls", "version_contrat": contrat]))
    #expect(installation.sert(.departsDuConseil) == offerts)
}
