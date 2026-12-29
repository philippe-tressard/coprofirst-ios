// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// L'invitation à mettre à jour (#890) : en tête de la page quand la résidence demande plus récent, et elle se
/// ferme.
final class MiseAJourUITests: XCTestCase {
    override func setUp() {
    }

    @MainActor
    private func lancer(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"] + arguments
        app.launch()
        return app
    }

    @MainActor
    func testLInvitationSeDitPuisSeFerme() throws {
        let app = lancer("-version-minimale", "v999.0")
        let fermer = app.elementAcces("bandeau.mise-a-jour.fermer")
        XCTAssertTrue(fermer.apparait(), "en tête du Fil")
        XCTAssertTrue(app.elementAcces("bandeau.mise-a-jour.lien").exists, "le lien vers l'App Store")
        LancementCaptures.capturer("mise-a-jour-fil")

        app.toucher(fermer)
        XCTAssertTrue(app.elementAcces("bandeau.mise-a-jour.lien").disparait(), "fermée")
    }

    @MainActor
    func testSansVersionDemandeeRienNeSeDit() throws {
        let app = lancer()
        XCTAssertTrue(app.tabBars.buttons["Résidence"].apparait())
        XCTAssertFalse(app.elementAcces("bandeau.mise-a-jour.lien").exists)
    }
}
