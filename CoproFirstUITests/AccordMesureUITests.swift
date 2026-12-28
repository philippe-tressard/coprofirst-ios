// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La question de la mesure d'audience (coprofirst#4226, #858) : posée à l'ouverture tant que le compte n'a
/// pas répondu, puis relue au Profil avec la réponse donnée. Sur l'API simulée.
final class AccordMesureUITests: XCTestCase {
    @MainActor
    private func lancer(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"] + arguments
        app.launch()
        return app
    }

    @MainActor
    func testLaQuestionSePoseALOuvertureEtLaReponseSeRelitAuProfil() throws {
        let app = lancer("-mesure-a-demander")
        let oui = app.elementAcces("mesure.oui")
        XCTAssertTrue(oui.apparait(), "la question, à l'ouverture")
        XCTAssertFalse(oui.isSelected, "rien n'est choisi d'avance")
        XCTAssertFalse(app.elementAcces("mesure.non").isSelected)
        app.toucher(oui)
        XCTAssertTrue(app.elementAcces("mesure.fermer").disparait(), "répondue, la question se ferme")

        app.ouvrirLeProfil()
        XCTAssertTrue(app.amener(oui, essais: 40), "la même question, sous « Vos droits »")
        XCTAssertTrue(oui.isSelected, "la réponse donnée")
        XCTAssertFalse(app.elementAcces("mesure.non").isSelected)
    }

    @MainActor
    func testFermerNEstPasRepondre() throws {
        let app = lancer("-mesure-a-demander")
        let fermer = app.elementAcces("mesure.fermer")
        XCTAssertTrue(fermer.apparait())
        app.toucher(fermer)
        XCTAssertTrue(fermer.disparait())
        app.ouvrirLeProfil()
        let oui = app.elementAcces("mesure.oui")
        XCTAssertTrue(app.amener(oui, essais: 40))
        XCTAssertFalse(oui.isSelected, "fermée sans réponse : aucune n'est marquée")
        XCTAssertFalse(app.elementAcces("mesure.non").isSelected)
    }

    /// À la première connexion, Face ID se propose d'abord ; la question suit, sans s'y empiler.
    @MainActor
    func testALaPremiereConnexionLaQuestionSuitFaceID() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "faceid", "-mesure-a-demander"]
        app.launch()
        let plusTard = app.elementAcces("faceid.plusTard")
        XCTAssertTrue(plusTard.apparait())
        XCTAssertFalse(app.elementAcces("mesure.oui").sonde(), "une feuille à la fois")
        app.toucher(plusTard)
        XCTAssertTrue(app.elementAcces("mesure.oui").apparait(), "la question, Face ID écarté")
    }

    /// L'alerte urgente touchée mène à son dossier : la question ne passe pas devant.
    @MainActor
    func testOuverteParUneAlerteLAppVaDAbordAuDossier() throws {
        let app = lancer("-mesure-a-demander", "-push-touchee", "/tickets/41")
        XCTAssertTrue(app.attendreDetailAffaire("A-0041"), "le dossier de l’alerte")
        XCTAssertFalse(app.elementAcces("mesure.fermer").sonde())
    }
}
