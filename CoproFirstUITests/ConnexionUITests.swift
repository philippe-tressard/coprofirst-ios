// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import UIKit
import XCTest

/// La connexion d'un seul toucher (#47), contre l'API simulée : aucune requête ne part.
final class ConnexionUITests: XCTestCase {
    /// Clavier levé sur le mot de passe, le bouton « Se connecter » était SOUS le
    /// clavier : le premier toucher tombait sur le clavier, `seConnecter()` ne partait pas.
    @MainActor
    func testUnSeulToucherSurSeConnecterOuvreLaResidence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "connexion"]
        app.launch()

        let email = app.textFields["connexion.email"]
        app.saisir("resident@example.com", dans: email)
        let motDePasse = app.secureTextFields["connexion.motDePasse"]
        app.saisir("secret", dans: motDePasse)

        // Le champ mot de passe a le focus : le bouton doit se voir au-dessus du clavier.
        let valider = app.buttons["connexion.valider"]
        XCTAssertTrue(valider.attendre("isHittable == true"), "le bouton se voit au-dessus du clavier")
        XCTAssertTrue(valider.attendre("isEnabled == true"), "la saisie complète rend le bouton actif")

        // Un toucher là où le bouton est dessiné, comme un doigt, une fois le clavier posé.
        app.toucherAuDessin(valider)
        // Un hôte jamais vu sur cet appareil : l'adresse se confirme d'abord (#82).
        // Puis la résidence s'ouvre dès la réponse du serveur, sans second toucher sur « Se connecter ».
        ConfirmationHoteUITests.confirmer(app, jusqua: app.buttons["faceid.plusTard"])
        XCTAssertFalse(valider.exists, "l'écran de connexion n'est plus affiché")
    }

    /// « Demander l'accès » ouvre la page de la résidence DANS l'app ; fermée, la connexion garde la saisie (#822).
    @MainActor
    func testDemanderLAccesResteDansLApp() throws {
        let app = LancementCaptures.lancer(ecran: "connexion")
        let email = app.elementAcces("connexion.email")
        app.saisir("resident@example.com", dans: email)
        let page = app.elementAcces("site.simule.adresse")
        // Amené au-dessus du clavier : `toucher` le fermerait par le milieu de la barre du haut, où la
        // pastille de la résidence reconnue ouvre « Résidences » à la place de la page. Un balayage, pas
        // `amener(_:sous:)` : son glissé part du champ du courriel, qui le garde pour son curseur.
        let demander = app.elementAcces("connexion.demanderAcces")
        let predictions = app.elementAcces("SystemInputAssistantView")
        XCTAssertTrue(app.amener(demander, auDessusDe: predictions), "le bouton au-dessus du clavier")
        app.toucher(demander, jusqua: page)
        XCTAssertTrue(page.label.hasSuffix("/auth/inscription"), page.label)
        app.toucher(app.elementAcces("site.simule.fermer"))
        XCTAssertTrue(page.disparait())
        XCTAssertEqual(email.value as? String, "resident@example.com")
        LancementCaptures.capturer("connexion-apres-inscription")
    }

    /// Un compte au mot de passe temporaire (#377) : rien d'autre ne s'ouvre avant d'en
    /// choisir un ; choisi, le compte relu ouvre la résidence.
    @MainActor
    func testUnMotDePasseTemporaireSeChoisitAvantTout() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "temporaire"])
        let actuel = app.secureTextFields["motDePasse.actuel"]
        XCTAssertTrue(actuel.apparait(), "« Choisir votre mot de passe », seul")
        // La pastille de la résidence, en tête du Fil : sur iPhone comme sur iPad, où la barre
        // latérale n'a pas de « Plus ».
        let residence = app.buttons["pastille.residence"]
        XCTAssertFalse(residence.exists, "la résidence ne s'ouvre pas encore")
        XCTAssertTrue(app.buttons["residence.deconnecter"].exists, "la déconnexion reste offerte")

        app.saisir("temporaire1", dans: actuel)
        let nouveau = app.secureTextFields["motDePasse.nouveau"]
        app.saisir("choisi-2026", dans: nouveau)
        let confirmation = app.secureTextFields["motDePasse.confirmation"]
        app.saisir("choisi-2026", dans: confirmation)
        app.toucher(app.buttons["motDePasse.valider"], jusqua: residence)
        XCTAssertFalse(actuel.exists, "la porte se lève : la résidence s'ouvre")
    }

    /// Le titre de la porte se lit en entier (#411) : dans le contenu, il passe à la ligne ;
    /// la barre, où « Se déconnecter » le tronquait en « Choisir votre mot de… », n'en a pas.
    @MainActor
    func testLeTitreDeLaPorteSeLitEnEntierAToutesTailles() throws {
        for taille in [LancementCaptures.Taille.parDefaut, .ax5] {
            let app = LancementCaptures.lancer(taille: taille, arguments: ["-compte", "temporaire"])
            let titre = app.elementAcces("motDePasse.titre")
            XCTAssertTrue(titre.apparait(), "\(taille) : le titre de la porte, dans le contenu")
            XCTAssertEqual(titre.label, "Choisir votre mot de passe", "\(taille) : le titre entier")
            let fenetre = app.windows.firstMatch.frame
            XCTAssertLessThanOrEqual(titre.frame.maxX, fenetre.maxX, "\(taille) : le titre tient dans la largeur")
            let barre = app.navigationBars.firstMatch
            XCTAssertFalse(
                barre.staticTexts["Choisir votre mot de passe"].exists, "\(taille) : aucun titre tronqué dans la barre")
            // Sur un écran étroit (l'iPhone), en AX5 il ne tient pas sur une ligne : il y passe à
            // la ligne au lieu d'être tronqué. L'iPad le tient sur une ligne (100 pt, PR #437).
            if taille == .ax5, fenetre.width < 500 {
                let ligne = UIFont.preferredFont(
                    forTextStyle: .largeTitle,
                    compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
                ).lineHeight
                XCTAssertGreaterThan(titre.frame.height, ligne * 1.5, "en AX5 sur iPhone, le titre passe à la ligne")
            }
            LancementCaptures.capturer("mot-de-passe-temporaire-\(taille)")
            app.terminate()
        }
    }

    /// La connexion FRAÎCHE d'un compte temporaire (#405) : le compte se lit avant que la
    /// résidence s'ouvre — la porte vient seule, jamais le Fil refusé avant elle.
    @MainActor
    func testUneConnexionFraicheMeneDroitALaPorteDuMotDePasseTemporaire() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "connexion", "-compte", "temporaire"]
        app.launch()

        let email = app.textFields["connexion.email"]
        app.saisir("resident@example.com", dans: email)
        let motDePasse = app.secureTextFields["connexion.motDePasse"]
        app.saisir("temporaire1", dans: motDePasse)
        ConfirmationHoteUITests.valider(app)
        // La porte, dès l'ouverture.
        ConfirmationHoteUITests.confirmer(app, jusqua: app.secureTextFields["motDePasse.actuel"])

        XCTAssertFalse(app.buttons["pastille.residence"].exists, "le Fil ne s'est pas ouvert avant elle")
        XCTAssertFalse(app.buttons["faceid.plusTard"].exists, "Face ID attend que la porte se lève")
    }
}
