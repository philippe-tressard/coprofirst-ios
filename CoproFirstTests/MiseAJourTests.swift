// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// L'invitation à mettre à jour (coprofirst#4301, #890) : seulement sous la version minimale servie.

@Suite struct MiseAJourTests {
    @Test(arguments: [
        ("1.5", "v1.6", true), ("1.5", "v1.5.1", true), ("0.8.99", "v0.8.400", true), ("1.5", "1.10", true),
        ("1.5", "v1.5", false), ("1.5", "v1.5.0", false), ("1.10", "v1.9", false), ("0.8.400", "v0.8.99", false),
        ("1.5", "", false), ("1.5", "bientôt", false), ("1.5", "v", false),
    ])
    func selonLaVersionServie(installee: String, minimale: String, proposee: Bool) {
        #expect(MiseAJour.proposee(installee: installee, minimale: minimale) == proposee)
    }

    @Test func cleAbsenteOuVersionInconnueNeDisentRien() {
        #expect(!MiseAJour.proposee(installee: "1.5", minimale: nil))
        #expect(!MiseAJour.proposee(installee: nil, minimale: "v9.0"))
    }

    @Test func laCleSeLitDansLaConfiguration() throws {
        let adresse = try #require(URL(string: "https://maj.test"))
        let cles = ["site_nom": "Résidence", "version_minimale_coprofirst-ios": "v1.6"]
        #expect(Installation(adresse: adresse, config: cles)?.versionMinimale == "v1.6")
        #expect(Installation(adresse: adresse, config: ["site_nom": "Résidence"])?.versionMinimale == nil)
    }
}
