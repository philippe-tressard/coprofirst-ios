// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Supprimer mon compte » (#166) : ce que la revue d'Apple joue (règle 5.1.1 v) — l'effacement depuis le
/// Profil, le mot de passe exigé ; une demande déposée avant reste retirable. Sur l'API simulée : « dernier »
/// comme mot de passe est refusé, comme le serveur refuse le dernier administrateur.
final class SuppressionCompteUITests: XCTestCase {
    @MainActor
    private func ouvrirLeProfil(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirLeProfil()
        return app
    }

    /// Une demande déposée avant l'effacement immédiat : elle attend, et se retire.
    @MainActor
    func testUneDemandeDeposeeSeRetire() throws {
        let app = ouvrirLeProfil(["-demande-suppression"])
        let retirer = app.elementAcces("profil.suppression.retirer")
        XCTAssertTrue(app.amenerAuBout(retirer), "le geste, sous « Vos droits »")
        XCTAssertFalse(app.elementAcces("profil.suppression.demander").exists)
        LancementCaptures.capturer("suppression-1-demande-envoyee")

        app.toucher(retirer)
        XCTAssertTrue(app.elementAcces("profil.suppression.demander").apparait(), "demande retirée")
    }

    // MARK: - L'effacement immédiat (#875)

    /// La feuille ouverte sur ses phrases, le geste fermé.
    @MainActor
    private func ouvrirLaSuppression(_ arguments: [String] = []) -> XCUIApplication {
        let app = ouvrirLeProfil(arguments)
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
        // La feuille dit ce qui sera effacé (phrases servies) avant de demander quoi que ce soit.
        let perte = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Ancien résident"))
            .firstMatch
        XCTAssertTrue(
            app.amener(perte, essais: 40, pourLire: true),
            "ce que la personne perd et ce qui reste, dit avant de confirmer")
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
        // La feuille part en animation, après l'arrivée de la connexion : son départ s'ATTEND (lue sans attente,
        // elle était encore là 0,4 s plus tard sur une machine lente, CI du 31/12/2026).
        XCTAssertTrue(
            app.navigationBars["Supprimer mon compte"].disparait(), "la feuille est partie avec l'espace")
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
