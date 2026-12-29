// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le stand-by d'un dossier (#879), contre l'API simulée : la pastille là où un dossier se montre, la case
/// dans la Suite du conseil, posée puis levée — prouvée par la fiche relue.
final class StandByUITests: XCTestCase {
    private let porte = ["-contrat", "4.40.0"]

    @MainActor
    private func ouvrirLeDossier(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        return app
    }

    @MainActor
    private func ouvrirLaSuite(_ app: XCUIApplication) {
        app.toucher(app.elementAcces("affaire.suite"), jusqua: app.elementAcces("suite.etat"))
    }

    /// Le commentaire est sous la case : au très grand texte, un `Form` ne le crée qu'une fois amené.
    @MainActor
    private func commenter(_ texte: String, dans app: XCUIApplication) {
        let champ = app.elementAcces("suite.texte")
        XCTAssertTrue(app.amener(champ, pourLire: true), "le commentaire")
        app.saisir(texte, dans: champ)
    }

    @MainActor
    private func enregistrerEteint(_ app: XCUIApplication) -> Bool {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", "suite.enregistrer"))
            .firstMatch.exists
    }

    @MainActor
    func testLeConseilMetEnPausePuisReprend() throws {
        let app = ouvrirLeDossier(porte)
        XCTAssertFalse(app.elementAcces("affaire.standby").exists, "le dossier n'est pas en pause")
        ouvrirLaSuite(app)
        let caseStandBy = app.elementAcces("suite.standby")
        XCTAssertTrue(app.amener(caseStandBy), "« En stand-by »")
        app.basculer(caseStandBy)
        XCTAssertTrue(app.elementAcces("suite.standby.reprise").apparait(), "la date de reprise")
        XCTAssertTrue(enregistrerEteint(app), "une pause se commente")
        LancementCaptures.capturer("standby-1-la-case")
        commenter("On attend le devis.", dans: app)
        app.toucher(app.elementAcces("suite.enregistrer"))

        let pastille = app.elementAcces("affaire.standby")
        XCTAssertTrue(pastille.apparait(), "la fiche relue le dit")
        XCTAssertTrue(pastille.label.hasPrefix("Stand-by jusqu’au "))
        LancementCaptures.capturer("standby-2-la-fiche")

        ouvrirLaSuite(app)
        XCTAssertTrue(app.amener(caseStandBy))
        app.basculer(caseStandBy)
        commenter("Il est arrivé.", dans: app)
        app.toucher(app.elementAcces("suite.enregistrer"))
        XCTAssertTrue(pastille.disparait(), "la pause est levée")
    }

    @MainActor
    func testUneInstallationAnterieureNOffrePasLaCase() throws {
        let app = ouvrirLeDossier([])
        ouvrirLaSuite(app)
        XCTAssertTrue(app.amener(app.elementAcces("suite.texte"), pourLire: true))
        XCTAssertFalse(app.elementAcces("suite.standby").exists)
    }

    /// Le dossier 38, en pause : dit sur sa carte du Fil, lue d'un trait.
    @MainActor
    func testLaCarteDuFilDitLaPause() throws {
        let app = LancementCaptures.lancer(arguments: porte)
        let carte = app.buttons["fil.ticket_mis_a_jour:38"]
        XCTAssertTrue(app.amener(carte, essais: 25), "le dossier en pause, au Fil")
        XCTAssertTrue(carte.label.contains("Stand-by jusqu’au "), carte.label)
        app.swipeUp()  // la pastille est au bas de la carte, sous la barre d'onglets
        LancementCaptures.capturer("standby-3-le-fil")
    }
}
