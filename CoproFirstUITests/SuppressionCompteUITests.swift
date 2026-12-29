// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Supprimer mon compte » (#166) : ce que la revue d'Apple joue (règle 5.1.1 v) — la
/// demande depuis le Profil, le mot de passe exigé, la demande retirable. Sur l'API
/// simulée : « refuse » comme mot de passe est refusé, comme le fait le serveur.
final class SuppressionCompteUITests: XCTestCase {
    @MainActor
    private func ouvrirLeProfil(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirLeProfil()
        return app
    }

    @MainActor
    func testLaDemandeSeFaitAvecLeMotDePasseEtSeRetire() throws {
        let app = ouvrirLeProfil()
        let demander = app.elementAcces("profil.suppression.demander")
        XCTAssertTrue(app.amenerAuBout(demander), "le geste, sous « Vos droits »")
        LancementCaptures.capturer("suppression-1-invitation")
        // La feuille s'ouvre JUSQU'À son titre : sous charge, le toucher se perdait et la
        // feuille ne montait pas (main b247512, lot 3, #282).
        app.toucher(demander, jusqua: app.navigationBars["Supprimer mon compte"], essais: 40)

        // La feuille dit ce qui sera effacé (phrases servies) avant de demander quoi que ce soit.
        let motDePasse = app.elementAcces("suppression.motDePasse")
        // Aux grandes tailles, la feuille défile : les phrases d'abord, le champ plus bas.
        let perte = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Ancien résident"))
            .firstMatch
        XCTAssertTrue(
            app.amener(perte, essais: 40, pourLire: true),
            "ce que la personne perd et ce qui reste, dit avant de confirmer")
        LancementCaptures.capturer("suppression-2a-ce-qui-reste")
        XCTAssertTrue(app.amener(motDePasse, essais: 40), "la confirmation demande le mot de passe")
        let confirmer = app.elementAcces("suppression.confirmer")
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", "suppression.confirmer"))
                .firstMatch.sonde(),
            "sans mot de passe, « Confirmer » reste fermé")
        LancementCaptures.capturer("suppression-2-confirmation")

        // Un mot de passe refusé par le serveur : la phrase du serveur, la feuille reste.
        app.saisir("refuse", dans: motDePasse, essais: 40)
        // « Confirmer », bouton de la barre de la feuille : `toucher` attend qu'il soit
        // touchable avant tout défilement — en faire défiler la feuille la fermait (#232, #217).
        app.toucher(confirmer)
        let refus = app.staticTexts["Mot de passe incorrect."].firstMatch
        XCTAssertTrue(app.amener(refus, essais: 20, pourLire: true), "le refus du serveur, en toutes lettres")
        LancementCaptures.capturer("suppression-3-refus")

        // Le bon mot de passe : la demande part, la feuille se ferme.
        // Efface « refuse » touche par touche : le menu « Tout sélectionner » dépend de la langue.
        let effacer = String(repeating: XCUIKeyboardKey.delete.rawValue, count: "refuse".count)
        app.saisir(effacer, dans: motDePasse, essais: 40)
        app.saisirAuFocus("secret", dans: motDePasse)
        app.toucher(confirmer)
        let retirer = app.elementAcces("profil.suppression.retirer")
        XCTAssertTrue(retirer.apparait(), "la demande est envoyée : on peut la retirer")
        XCTAssertFalse(app.elementAcces("profil.suppression.demander").exists)
        LancementCaptures.capturer("suppression-4-demande-envoyee")

        // Retirée : le compte est conservé, le geste revient.
        app.toucher(retirer)
        XCTAssertTrue(app.elementAcces("profil.suppression.demander").apparait(), "demande retirée")
    }

    // MARK: - L'effacement immédiat (#875)

    /// Là où la résidence efface aussitôt : la feuille ouverte sur ses phrases, le geste fermé.
    @MainActor
    private func ouvrirLaSuppression(_ arguments: [String] = []) -> XCUIApplication {
        let app = ouvrirLeProfil(["-contrat", "4.39.0"] + arguments)
        let supprimer = app.elementAcces("profil.suppression.demander")
        XCTAssertTrue(app.amenerAuBout(supprimer), "le geste, sous « Vos droits »")
        XCTAssertTrue(
            app.staticTexts["La suppression est prise en compte immédiatement, sans retour arrière."].firstMatch
                .apparait(), "l'essentiel se dit avant d'ouvrir")
        LancementCaptures.capturer("effacement-1-section")
        app.toucher(supprimer, jusqua: app.navigationBars["Supprimer mon compte"], essais: 40)
        LancementCaptures.capturer("effacement-2-consequences")
        return app
    }

    /// Le mot de passe, puis le geste : hors de l'écran, une rangée du formulaire n'existe pas encore, on l'y amène.
    @MainActor
    private func confirmer(_ motDePasse: String, enPlaceDe ancien: String = "", _ app: XCUIApplication) {
        let champ = app.elementAcces("suppression.motDePasse"), geste = app.elementAcces("suppression.confirmer")
        XCTAssertTrue(app.amener(champ, essais: 40), "le mot de passe se demande")
        let effacer = String(repeating: XCUIKeyboardKey.delete.rawValue, count: ancien.count)
        app.saisir(effacer + motDePasse, dans: champ, essais: 40)
        // Le clavier se ferme D'ABORD : fermé après, au très grand texte, la page se recompose et perd le geste.
        app.toucherAuDessin(app.navigationBars["Supprimer mon compte"])
        XCTAssertTrue(app.amener(geste, essais: 40), "le geste, sous la saisie")
        app.toucher(geste, essais: 40)
    }

    @MainActor
    func testLeCompteSEffaceEtLAppRevientALaConnexion() throws {
        let app = ouvrirLaSuppression()
        let raison = app.elementAcces("suppression.raison")
        XCTAssertTrue(app.amener(raison, essais: 40), "une raison se propose")
        let depart = app.descendants(matching: .any)["Départ du locataire"].firstMatch
        app.toucher(raison, jusqua: depart, essais: 40)
        app.toucher(depart)
        XCTAssertTrue(
            app.elementDisant("suppression.raison", "Départ du locataire").apparait(), "la raison retenue s'y lit")
        let confirmer = app.elementAcces("suppression.confirmer")
        XCTAssertTrue(app.amener(confirmer, essais: 40, pourLire: true))
        XCTAssertTrue(confirmer.attendre("isEnabled == false"), "sans mot de passe, le geste reste fermé")
        LancementCaptures.capturer("effacement-3-saisie")

        // Le refus du serveur se lit dans la feuille, et rien ne s'efface.
        self.confirmer("dernier", app)
        let refus = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "plus aucun compte Admin"))
            .firstMatch
        XCTAssertTrue(app.amener(refus, essais: 20, pourLire: true), "la phrase du serveur")
        LancementCaptures.capturer("effacement-4-refus")

        self.confirmer("secret", enPlaceDe: "dernier", app)
        XCTAssertTrue(
            app.staticTexts["Votre compte a été supprimé."].firstMatch.apparait(), "dit à la connexion")
        XCTAssertTrue(app.elementAcces("connexion.email").apparait())
        XCTAssertFalse(app.navigationBars["Supprimer mon compte"].exists, "la feuille est partie avec l'espace")
        LancementCaptures.capturer("effacement-5-connexion")
    }

    /// La revue d'Apple joue la démonstration : le geste aboutit, le compte reste.
    @MainActor
    func testLaDemonstrationGardeLeCompte() throws {
        let app = ouvrirLaSuppression(["-demonstration"])
        confirmer("secret", app)
        let phrase = app.staticTexts["Démonstration : le compte est conservé."].firstMatch
        XCTAssertTrue(app.amener(phrase, essais: 20, pourLire: true))
        XCTAssertTrue(app.elementAcces("profil.suppression.demander").exists, "la session reste ouverte")
        LancementCaptures.capturer("effacement-6-demonstration")
    }

    /// L'export des données de navigation, sous le même « Vos droits » : préparé, il se partage.
    @MainActor
    func testLExportSePrepareEtSePartage() throws {
        let app = ouvrirLeProfil()
        let tout = app.descendants(matching: .any)
        let partager = tout["Partager l'export"].firstMatch
        let exporter = tout["Exporter mes données de navigation"].firstMatch
        XCTAssertTrue(app.amenerAuBout(exporter), "le geste, sous « Vos droits »")
        app.toucher(exporter, jusqua: partager, essais: 40)
        app.toucher(partager, jusqua: tout["ActivityListView"].firstMatch, essais: 40)
    }
}
