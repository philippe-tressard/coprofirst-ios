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
        XCTAssertTrue(app.elementAcces("mesure.aide").exists, "à quoi sert un accord")
        XCTAssertTrue(app.elementAcces("profil.droits").exists, "vos droits, dans la fenêtre")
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

    /// La résidence dit quand la montrer (coprofirst#4255) : sans réponse, mais pas à cette ouverture.
    @MainActor
    func testLaResidenceDitQuandMontrerLaQuestion() throws {
        let app = lancer("-mesure-a-demander", "-question-mesure", "non")
        app.ouvrirLeProfil()
        XCTAssertFalse(app.elementAcces("mesure.fermer").sonde(), "rien à l'ouverture")
        let oui = app.elementAcces("mesure.oui")
        XCTAssertTrue(app.amener(oui, essais: 40), "la question reste au Profil")
        XCTAssertFalse(oui.isSelected)
    }

    /// La fenêtre part dès la réponse notée, avant la relecture : la confirmation se dit quand même.
    @MainActor
    func testLaConfirmationSeDitQuandLaRelectureTraine() throws {
        let app = lancer("-mesure-a-demander", "-delai-profil", "3000")
        let oui = app.elementAcces("mesure.oui")
        XCTAssertTrue(oui.apparait())
        app.toucher(oui)
        XCTAssertTrue(app.elementAcces("mesure.fermer").disparait())
        XCTAssertTrue(app.staticTexts["Votre accord est enregistré."].apparait())
    }

    /// Les deux réponses sont à l'écran dès l'ouverture, même au plus grand texte : le reste défile au-dessus.
    @MainActor
    func testLesDeuxReponsesRestentALEcranAuPlusGrandTexte() throws {
        let app = lancer(
            "-mesure-a-demander", "-question-mesure", "oui", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXXXL")
        let oui = app.elementAcces("mesure.oui")
        let non = app.elementAcces("mesure.non")
        XCTAssertTrue(oui.apparait())
        let ecran = app.windows.firstMatch.frame
        XCTAssertTrue(ecran.contains(oui.frame), "« Oui » entier à l'écran")
        XCTAssertTrue(ecran.contains(non.frame), "« Non » entier à l'écran")
        XCTAssertLessThan(app.elementAcces("mesure.question").frame.minY, oui.frame.minY)
    }

    /// Qui avait dit « Non » avant : la question revient, peut attendre, et dit ce qui change (coprofirst#4287).
    @MainActor
    func testLaQuestionReposeeSeDitEtPeutAttendre() throws {
        let app = lancer("-mesure-reposee", "-contrat", "4.38.0")
        XCTAssertTrue(app.elementAcces("mesure.reposee").apparait())
        XCTAssertFalse(app.elementAcces("mesure.non").isSelected)
        let plusTard = app.elementAcces("mesure.plusTard")
        app.toucher(plusTard)
        XCTAssertTrue(app.elementAcces("mesure.fermer").disparait())
    }

    /// Les deux réponses restent à l'écran avec « Plus tard » dessous, au plus grand texte.
    @MainActor
    func testAvecPlusTardLesReponsesRestentALEcranAuPlusGrandTexte() throws {
        let app = lancer(
            "-mesure-a-demander", "-mesure-anonyme", "-contrat", "4.38.0",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        let oui = app.elementAcces("mesure.oui")
        XCTAssertTrue(oui.apparait())
        let ecran = app.windows.firstMatch.frame
        for identifiant in ["mesure.oui", "mesure.non", "mesure.plusTard"] {
            XCTAssertTrue(ecran.contains(app.elementAcces(identifiant).frame), identifiant)
        }
    }

    /// L'alerte urgente touchée mène à son dossier : la question ne passe pas devant.
    @MainActor
    func testOuverteParUneAlerteLAppVaDAbordAuDossier() throws {
        let app = lancer("-mesure-a-demander", "-push-touchee", "/tickets/41")
        XCTAssertTrue(app.attendreDetailAffaire("A-0041"), "le dossier de l’alerte")
        XCTAssertFalse(app.elementAcces("mesure.fermer").sonde())
    }
}
