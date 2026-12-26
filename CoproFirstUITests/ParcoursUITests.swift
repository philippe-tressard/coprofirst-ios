// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le parcours v2, contre l'API simulée : aucune requête ne part.
final class ParcoursUITests: XCTestCase {
    @MainActor
    func testDeLAccueilAuFilParLaConnexion() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee"]
        app.launch()

        let residence = app.textFields["connexion.residence"]
        app.toucher(app.buttons["accueil.entrer"], jusqua: residence)
        app.saisir("inconnue.example.com", dans: residence)
        XCTAssertTrue(
            app.staticTexts[
                "Cette adresse répond, mais aucune résidence n'y est installée. "
                    + "Vérifiez-la sur votre fiche d'arrivée."
            ].apparait(),
            "un hôte inconnu (421) se dit en une phrase")

        let effacer = String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30)
        app.saisirAuFocus(effacer + "ancienne.example.com", dans: residence)
        XCTAssertTrue(
            app.staticTexts[
                "Cette résidence doit être mise à jour pour s'ouvrir dans l'app. Prévenez son administrateur."
            ].apparait(),
            "une résidence sous le plancher le dit (#83)")

        app.saisirAuFocus(effacer + "tilleuls.example.com", dans: residence)
        XCTAssertTrue(app.staticTexts["Résidence Les Tilleuls"].apparait(), "reconnue")

        let email = app.textFields["connexion.email"]
        app.saisir("resident@example.com\n", dans: email)
        let motDePasse = app.secureTextFields["connexion.motDePasse"]
        app.saisirAuFocus("refuse\n", dans: motDePasse)
        // Saisie à la main, jamais vue : l'adresse se confirme avant le mot de passe (#82).
        ConfirmationHoteUITests.confirmer(
            app, jusqua: app.staticTexts["Adresse électronique ou mot de passe incorrect."])

        app.saisir("\n", dans: email)
        app.saisirAuFocus(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "secret\n", dans: motDePasse)

        let plusTard = app.buttons["faceid.plusTard"]
        XCTAssertTrue(plusTard.apparait(), "Face ID proposé après la 1ʳᵉ connexion")
        app.toucher(plusTard, jusqua: app.staticTexts["Fuite d'eau au plafond du parking"])
        XCTAssertTrue(app.buttons["pastille.residence"].exists)
    }

    @MainActor
    func testLaDemoSOuvreDUnToucher() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee"]
        app.launch()

        let conseil = app.buttons["demo.user-cs"]
        app.toucher(app.buttons["accueil.demo"], jusqua: conseil)
        app.toucher(conseil, jusqua: app.staticTexts["Fuite d'eau au plafond du parking"])
    }

    @MainActor
    func testLaBarreAfficheLesLibellesCourts() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"]
        app.launch()
        let barre = app.tabBars.firstMatch
        XCTAssertTrue(barre.apparait())
        for libelle in ["Fil d'activité", "Résidence", "Dossiers", "Accès", "Plus"] {
            XCTAssertTrue(barre.buttons[libelle].exists, "« \(libelle) » dans la barre")
        }
        XCTAssertFalse(barre.buttons["Mes lots & accès"].exists)
        // Jusqu'au titre : l'écran garde le sien.
        app.toucher(barre.buttons["Accès"], jusqua: app.navigationBars["Mes lots & accès"])
    }

    @MainActor
    func testUnePageRenommeeGardeSonNomDansLaBarre() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil", "-page-renommee"]
        app.launch()
        let barre = app.tabBars.firstMatch
        XCTAssertTrue(barre.apparait())
        XCTAssertTrue(barre.buttons["Clés et badges"].exists)
        XCTAssertFalse(barre.buttons["Accès"].exists)
    }

    @MainActor
    func testLaPastilleMontreLesRolesEtSeDeconnecte() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"]
        app.launch()
        let logement = app.buttons["fil.lot"]
        XCTAssertTrue(logement.apparait(), "le logement en haut à gauche")
        XCTAssertLessThan(logement.frame.maxX, app.buttons["pastille.residence"].frame.minX, "à gauche de la résidence")

        let roles = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Conseil syndical")).firstMatch
        // Un toucher perdu sous charge se reprend, déclaré (#183 ; échantillon iPad de #312).
        app.toucher(app.buttons["pastille.residence"], jusqua: roles)

        // La feuille d'action expose son bouton deux fois (feuille et menu) : le premier.
        let confirmer = app.buttons["sortie.confirmer"].firstMatch
        // Jusqu'à la feuille : nu, un toucher perdu sur l'échantillon iPad la laissait fermée (#670).
        app.toucher(app.buttons["residence.deconnecter"], jusqua: confirmer)
        XCTAssertTrue(confirmer.apparait(), "le geste se confirme")
        app.toucher(confirmer)

        let adresse = app.textFields["connexion.residence"]
        XCTAssertTrue(adresse.apparait(), "retour à la connexion")
        XCTAssertEqual(adresse.value as? String, "tilleuls.example.com", "adresse pré-remplie")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "le fil n'est plus affiché")
    }

    /// Un libellé de logement trop long se tronque : la pastille de la résidence reste
    /// dans la barre (avant, iOS la repliait dans un menu « … »).
    @MainActor
    func testUnLogementLongNeChassePasLaResidence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil", "-logement-long"]
        app.launch()
        let logement = app.buttons["fil.lot"]
        XCTAssertTrue(logement.apparait())
        let residence = app.buttons["pastille.residence"]
        XCTAssertTrue(residence.apparait() && residence.isHittable, "la résidence reste visible")
        XCTAssertTrue(app.buttons["cloche"].isHittable, "la cloche aussi")
        XCTAssertLessThan(logement.frame.maxX, residence.frame.minX)
        LancementCaptures.capturer("fil-logement-long")

        app.toucher(logement, jusqua: app.navigationBars["Mes lots & accès"])
        // Le geste ouvre Mes lots & accès : l'onglet est retenu (attendu, la barre s'anime).
        XCTAssertTrue(app.tabBars.buttons["Accès"].attendre("isSelected == true"), "l'onglet Accès est retenu")
    }

    /// Aux tailles d'accessibilité, le logement redescend sous le titre : dans la barre,
    /// iOS y coincerait le titre entre les deux côtés.
    @MainActor
    func testEnTresGrandTexteLeLogementPasseSousLeTitre() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-api-simulee", "-ecran", "fil", "-logement-long",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        app.launch()
        let logement = app.buttons["fil.lot"]
        XCTAssertTrue(logement.apparait())
        let residence = app.buttons["pastille.residence"]
        XCTAssertTrue(residence.apparait() && residence.isHittable)
        XCTAssertGreaterThan(logement.frame.minY, residence.frame.maxY, "sous la barre, pas dedans")
    }
}
