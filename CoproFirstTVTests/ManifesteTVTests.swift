// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

/// Le manifeste de l'Apple TV est DANS l'app construite (#218, lot 5), à la
/// racine du paquet, où Apple le lit — comme `ManifesteConfidentialiteTests` pour l'iPhone.
/// Son accord avec le code se juge dans le dépôt (`scripts/verifier-confidentialite.py`) ;
/// ici, ce que seule l'app construite montre.
struct ManifesteTVTests {
    @Test func leManifesteEstEmbarqueALaRacineEtNeDeclareQueLaMesure() throws {
        let adresse = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        #expect(adresse.deletingLastPathComponent().standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL)
        let lu = try PropertyListSerialization.propertyList(from: Data(contentsOf: adresse), format: nil)
        let manifeste = try #require(lu as? [String: Any])
        #expect(manifeste["NSPrivacyTracking"] as? Bool == false)
        #expect((manifeste["NSPrivacyTrackingDomains"] as? [String]) == [])
        // La TV d'un compte ne collecte que ses pages vues (#456), liées au compte, pour l'analyse.
        let collectes = try #require(manifeste["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        #expect(collectes.compactMap { $0["NSPrivacyCollectedDataType"] as? String }
            == ["NSPrivacyCollectedDataTypeProductInteraction"])
        #expect(collectes.first?["NSPrivacyCollectedDataTypeLinked"] as? Bool == true)
        #expect(collectes.first?["NSPrivacyCollectedDataTypeTracking"] as? Bool == false)
        #expect(collectes.first?["NSPrivacyCollectedDataTypePurposes"] as? [String]
            == ["NSPrivacyCollectedDataTypePurposeAnalytics"])
        #expect((manifeste["NSPrivacyAccessedAPITypes"] as? [Any])?.isEmpty == true)
    }
}
