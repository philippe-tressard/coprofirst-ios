// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La proposition de reclassement d'un dossier Bug (#717, coprofirst#3733) : l'encart sous la
/// carte, chaque bouton confirmé, l'encart retiré une fois décidé — contre l'API simulée, dont
/// le dossier Bug 47 reçoit la proposition. La résidence sert le contrat 3.17.0 (`-contrat`) :
/// la porte du reclassement y est ouverte. Captures : `LancementCaptures`.
final class ReclassementUITests: XCTestCase {
    private static let lancement = ["-lien", "https://tilleuls.example.com/tickets/47", "-contrat", "3.17.0"]

    @MainActor
    func testReclasserLeDossierRetireLEncart() throws {
        let app = LancementCaptures.lancer(arguments: Self.lancement)
        XCTAssertTrue(app.attendreDetailAffaire("A-0047"))
        let encart = app.elementAcces("reclassement.encart")
        XCTAssertTrue(encart.apparait(), "l'encart, sous la carte")
        XCTAssertTrue(app.elementAcces("reclassement.garder").exists, "« Garder privé »")
        // Au très grand texte, l'encart descend sous la carte : ses boutons à l'écran avant la capture.
        let reclasser = app.elementAcces("reclassement.reclasser")
        _ = Attente.repeter(auPlus: 8, tantQue: !reclasser.isHittable) { app.swipeUp() }
        LancementCaptures.capturer("reclassement-1-encart")

        app.toucher(app.elementAcces("reclassement.reclasser"), jusqua: app.elementAcces("reclassement.confirmer"))
        LancementCaptures.capturer("reclassement-2-confirmation")
        app.toucher(app.elementAcces("reclassement.confirmer"))
        XCTAssertTrue(encart.disparait(), "décidé, l'encart s'en va")
        XCTAssertTrue(app.attendreDetailAffaire("A-0047"), "la fiche reste ouverte, relue")
    }

    @MainActor
    func testGarderPriveSeConfirmeEtSAnnule() throws {
        let app = LancementCaptures.lancer(arguments: Self.lancement)
        XCTAssertTrue(app.attendreDetailAffaire("A-0047"))
        let encart = app.elementAcces("reclassement.encart")
        XCTAssertTrue(encart.apparait())

        let confirmer = app.elementAcces("reclassement.confirmer")
        app.toucher(app.elementAcces("reclassement.garder"), jusqua: confirmer)
        app.toucher(app.alerts.firstMatch.buttons["Annuler"])
        XCTAssertTrue(confirmer.disparait())
        XCTAssertTrue(encart.exists, "annulé, rien n'a changé")

        app.toucher(app.elementAcces("reclassement.garder"), jusqua: confirmer)
        app.toucher(confirmer)
        XCTAssertTrue(encart.disparait(), "gardé privé, l'encart s'en va")
    }

    /// Une résidence qui ne sert pas la route (au plancher) : aucun encart.
    @MainActor
    func testSousLaPorteAucunEncart() throws {
        let app = LancementCaptures.lancer(arguments: ["-lien", "https://tilleuls.example.com/tickets/47"])
        XCTAssertTrue(app.attendreDetailAffaire("A-0047"))
        XCTAssertFalse(app.elementAcces("reclassement.encart").exists)
    }
}
