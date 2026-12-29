// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La revue des moyens d'entrer, à la connexion qui suit une réinitialisation (#868).
final class MoyensDEntreeUITests: XCTestCase {
    @MainActor
    private func seConnecter() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "connexion", "-compte", "moyens-a-revoir", "-avis-durable"]
        app.launch()
        app.saisir("resident@example.com", dans: app.textFields["connexion.email"])
        app.saisir("nouveau-2026", dans: app.secureTextFields["connexion.motDePasse"])
        ConfirmationHoteUITests.valider(app)
        ConfirmationHoteUITests.confirmer(app, jusqua: app.elementAcces("moyens.titre"))
        return app
    }

    @MainActor
    func testChaqueLigneSeGardeOuSeRetireAvecLeMotDePasse() throws {
        let app = seConnecter()
        let garder = app.elementAcces("moyens.passkey-3.garder")
        XCTAssertTrue(garder.apparait(), "la passkey, à garder ou à retirer")
        XCTAssertFalse(app.buttons["pastille.residence"].exists, "la résidence attend")
        XCTAssertTrue(ConfirmationHoteUITests.etat(app, "moyens.enregistrer", actif: false), "rien de choisi")
        LancementCaptures.capturer("moyens-1-revue")

        app.retenir(garder)
        app.retenir(app.elementAcces("moyens.identite-3.retirer"))
        let motDePasse = app.elementAcces("moyens.motDePasse")
        let enregistrer = app.elementAcces("moyens.enregistrer")
        // Sur l'iPhone Duo fermé, le champ n'est qu'à moitié à l'écran, tout en bas : le toucher s'y perdait.
        XCTAssertTrue(app.amenerAuBout(enregistrer), "« Enregistrer », sous le mot de passe")
        app.saisir("refuse", dans: motDePasse)
        app.toucher(enregistrer)
        XCTAssertTrue(app.libelleAcces("Mot de passe actuel incorrect.").apparait(), "la phrase du serveur")

        app.saisir("-bis", dans: motDePasse)
        app.toucher(enregistrer)
        XCTAssertTrue(app.elementAcces("moyens.titre").disparait(), "répondu : la porte se lève")
        XCTAssertTrue(app.libelleAcces("Vos réponses sont enregistrées.").apparait())
    }

    @MainActor
    func testPlusTardLaisseEntrerSansRepondre() throws {
        let app = seConnecter()
        XCTAssertFalse(app.elementAcces("residence.deconnecter").exists, "« Plus tard » tient sa place")
        app.toucher(app.elementAcces("residence.plusTard"))
        XCTAssertTrue(app.elementAcces("moyens.titre").disparait())
        XCTAssertFalse(app.libelleAcces("Vos réponses sont enregistrées.").exists, "rien n'est parti")
    }
}
