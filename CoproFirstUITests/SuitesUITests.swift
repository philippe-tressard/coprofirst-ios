// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le nombre de suites d'un dossier sur sa carte repliée (coprofirst#3853), contre l'API
/// simulée : au Fil et dans la liste des Dossiers, plusieurs (3, 12), une seule (« 1 suite »),
/// zéro servi et non servi (rien). Une carte se lit d'un bloc (VoiceOver) : son libellé porte
/// le compte.
final class SuitesUITests: XCTestCase {
    @MainActor
    func testLaCarteDuFilDitSesSuites() throws {
        let app = LancementCaptures.lancer()
        let plusieurs = app.elementAcces("fil.ticket_ouvert:41")
        XCTAssertTrue(plusieurs.apparait(), "le fil est chargé")
        XCTAssertTrue(plusieurs.label.contains("3 suites"), plusieurs.label)
        let une = app.elementAcces("fil.ticket_mis_a_jour:44")
        XCTAssertTrue(app.amener(une, pourLire: true))
        XCTAssertTrue(une.label.contains("1 suite,"), une.label)
        let nonServi = app.elementAcces("fil.publication:12")
        XCTAssertTrue(app.amener(nonServi, pourLire: true))
        XCTAssertFalse(nonServi.label.contains("suite"), "non servi : rien — \(nonServi.label)")
        LancementCaptures.capturer("suites-1-fil-3-1-rien")

        let douze = app.elementAcces("fil.ticket_mis_a_jour:38")
        XCTAssertTrue(app.amener(douze, pourLire: true))
        XCTAssertTrue(douze.label.contains("12 suites"), douze.label)
        let zero = app.elementAcces("fil.ticket_mis_a_jour:45")
        XCTAssertTrue(app.amener(zero, pourLire: true))
        XCTAssertFalse(zero.label.contains("suite"), "zéro servi : rien — \(zero.label)")
        LancementCaptures.capturer("suites-2-fil-12-zero")
    }

    @MainActor
    func testLaCarteDUnDossierDitSesSuites() throws {
        let app = LancementCaptures.lancer(ecran: "affaires")
        let ongletDossiers = app.descendants(matching: .any)["Dossiers"].firstMatch
        let plusieurs = app.elementAcces("affaires.carte.A-0041")
        app.toucherLOnglet(ongletDossiers, jusqua: plusieurs)
        XCTAssertTrue(plusieurs.apparait(), "la liste est chargée")
        XCTAssertTrue(plusieurs.label.contains("3 suites"), plusieurs.label)
        let aucune = app.elementAcces("affaires.carte.A-0039")
        XCTAssertTrue(app.amener(aucune, pourLire: true))
        XCTAssertFalse(aucune.label.contains("suite"), "aucune suite : rien — \(aucune.label)")
        let une = app.elementAcces("affaires.carte.A-0040")
        XCTAssertTrue(app.amener(une, pourLire: true))
        XCTAssertTrue(une.label.contains("1 suite,"), une.label)
        LancementCaptures.capturer("suites-3-dossiers-3-rien-1")

        let douze = app.elementAcces("affaires.carte.A-0038")
        XCTAssertTrue(app.amener(douze, pourLire: true))
        XCTAssertTrue(douze.label.contains("12 suites"), douze.label)
        LancementCaptures.capturer("suites-4-dossiers-12")
    }
}
