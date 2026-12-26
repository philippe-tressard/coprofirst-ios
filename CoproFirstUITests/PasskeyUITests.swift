// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La connexion par passkey (#725), contre l'API simulée : la feuille d'iOS n'est pas pilotée,
/// l'appareil simulé dit ce qu'il en fait (`-passkey`). La résidence sert le contrat 3.20.0
/// (`-contrat`) : la porte de la passkey y est ouverte. Captures : `LancementCaptures`.
final class PasskeyUITests: XCTestCase {
    @MainActor
    private static func lancer(_ issue: String, contrat: String? = "3.20.0") -> XCUIApplication {
        LancementCaptures.lancer(
            ecran: "connexion", arguments: ["-passkey", issue] + (contrat.map { ["-contrat", $0] } ?? []))
    }

    /// Aucune adresse à saisir : la passkey ouvre la résidence, sans confirmation d'hôte —
    /// aucun secret ne part.
    @MainActor
    func testLaPasskeyOuvreLaResidence() throws {
        let app = Self.lancer("reussie")
        let passkey = app.elementAcces("connexion.passkey")
        XCTAssertTrue(passkey.apparait(), "« Se connecter avec une passkey », sous « Se connecter »")
        LancementCaptures.capturer("passkey-1-connexion")
        app.toucher(passkey, jusqua: app.elementAcces("faceid.plusTard"))
        XCTAssertFalse(app.elementAcces("connexion.valider").exists, "l'écran de connexion n'est plus affiché")
    }

    /// Une passkey que le serveur ne reconnaît pas : sa phrase, et l'écran reste.
    @MainActor
    func testUnePasskeyRefuseeSeDit() throws {
        let app = Self.lancer("refusee")
        let passkey = app.elementAcces("connexion.passkey")
        XCTAssertTrue(passkey.apparait())
        let phrase = app.descendants(matching: .any)["Passkey non reconnue."]
        app.toucher(passkey, jusqua: phrase)
        XCTAssertTrue(app.elementAcces("connexion.valider").exists, "l'écran de connexion reste")
    }

    /// La feuille fermée n'est pas une erreur : rien ne s'affiche, le bouton reste offert.
    @MainActor
    func testUneFeuilleFermeeNeDitRien() throws {
        let app = Self.lancer("annulee")
        let passkey = app.elementAcces("connexion.passkey")
        XCTAssertTrue(passkey.apparait())
        app.toucher(passkey)
        XCTAssertTrue(
            ConfirmationHoteUITests.etat(app, "connexion.passkey", actif: true),
            "la cérémonie finie, le bouton revient")
        XCTAssertFalse(app.elementAcces("connexion.passkey.echec").sonde(), "aucune phrase d'échec")
    }

    /// Une résidence qui ne sert pas la connexion par passkey (au plancher) : aucun bouton.
    @MainActor
    func testSousLaPorteAucunBouton() throws {
        let app = Self.lancer("reussie", contrat: nil)
        XCTAssertTrue(app.elementAcces("connexion.valider").apparait(), "l'écran est posé")
        XCTAssertFalse(app.elementAcces("connexion.passkey").sonde(), "pas de passkey sous la porte")
    }

    /// Le mot de passe seul d'un administrateur qui a sa passkey : la phrase du serveur, qui
    /// mène au bouton de la passkey, juste dessous.
    @MainActor
    func testLeMotDePasseSeulDitDUtiliserLaPasskey() throws {
        let app = Self.lancer("reussie")
        let email = app.elementAcces("connexion.email")
        app.saisir("admin@example.com", dans: email)
        let motDePasse = app.elementAcces("connexion.motDePasse")
        app.saisir("passkey", dans: motDePasse)
        ConfirmationHoteUITests.valider(app)
        // La phrase du serveur, pas « identifiants incorrects ».
        let phrase = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "se connecte avec sa passkey")
        ).firstMatch
        ConfirmationHoteUITests.confirmer(app, jusqua: phrase)
        XCTAssertTrue(app.elementAcces("connexion.passkey").exists)
    }

    /// Profil › Sécurité (#814) : « Passkeys » mène au site, où elles s'enregistrent.
    @MainActor
    func testLeProfilMeneAuSitePourSesPasskeys() throws {
        let app = LancementCaptures.lancer(arguments: ["-passkey", "reussie", "-contrat", "3.20.0"])
        app.ouvrirLeProfil()
        let ligne = app.elementAcces("profil.passkeys")
        XCTAssertTrue(app.amener(ligne), "la résidence offre les passkeys : la ligne paraît")
        LancementCaptures.capturer("profil-passkeys")
        app.toucher(ligne, jusqua: app.elementAcces("passkey.siteSimule.enregistrer"))
    }

    /// Une résidence qui n'offre pas les passkeys : aucune ligne.
    @MainActor
    func testSansPasskeysLeProfilNEnDitRien() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        XCTAssertTrue(app.amener(app.libelleAcces("Modifier le mot de passe")), "la section Sécurité est là")
        XCTAssertFalse(app.elementAcces("profil.passkeys").sonde())
    }
}
