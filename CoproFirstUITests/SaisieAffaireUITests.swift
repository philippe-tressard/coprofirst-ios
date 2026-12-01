// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Nouvelle affaire » selon la saisie du compte (#69), contre l'API simulée : en
/// Essentielle (le défaut du serveur), l'urgence d'une question se range dans « Plus de
/// détails », celle d'une panne reste à son rang ; en Complète, tout est à son rang ; le
/// choix se fait au Profil et vaut aussitôt.
///
/// `TEST_RUNNER_CAPTURES=<dossier>` et `TEST_RUNNER_THEME=clair|sombre` : les captures de la PR.
@MainActor
final class SaisieAffaireUITests: XCTestCase {
    private func lancer(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(ecran: "affaires", arguments: arguments)
        ouvrirAffaires(app)
        return app
    }

    private func ouvrirAffaires(_ app: XCUIApplication) {
        let onglet = app.descendants(matching: .any)["Affaires"].firstMatch
        app.toucher(onglet, jusqua: el(app, "affaires.nouvelle"))
    }

    private func el(_ app: XCUIApplication, _ identifiant: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifiant).firstMatch
    }

    /// Un élément de cet identifiant dit-il `texte` (libellé ou valeur) ?
    private func lu(_ app: XCUIApplication, _ identifiant: String, contient texte: String) -> Bool {
        app.elementDisant(identifiant, texte).apparait()
    }

    private func nouvelle(_ app: XCUIApplication, categorie: String) {
        app.toucher(el(app, "affaires.nouvelle"))
        let vignette = el(app, "nouvelle.categorie.\(categorie)")
        XCTAssertTrue(vignette.apparait())
        // Choisir est idempotent : repris jusqu'à la vignette retenue (#282).
        app.toucher(vignette, jusqua: app.elementRetenu("nouvelle.categorie.\(categorie)"))
    }

    /// La grille des catégories remontée jusqu'à ce que `vignette` soit tout entière SOUS la barre
    /// de la feuille. Un seul `swipeDown()` l'a laissée à moitié dessous (y 86,7 à 165,4, la barre
    /// de 78 à 132) : le toucher, au centre, partait sur la barre, trois fois sans effet (#498,
    /// main 55b37b2). Lu sur les cadres : `isHittable` dit touchable un centre passé sous une barre.
    private func remonter(_ app: XCUIApplication, jusqua vignette: XCUIElement) -> Bool {
        let barre = app.navigationBars["Nouvelle affaire"]
        let dessous = { vignette.exists && barre.exists && vignette.frame.minY >= barre.frame.maxY }
        Attente.repeter(auPlus: 6, tantQue: !dessous()) { app.swipeDown() }
        return dessous()
    }

    func testEnEssentielleLUrgenceDUneQuestionSeRange() throws {
        let app = lancer()
        nouvelle(app, categorie: "question")
        XCTAssertTrue(lu(app, "nouvelle.modeSaisie", contient: "Saisie essentielle"), "la phrase dit la saisie")
        XCTAssertTrue(app.amener(el(app, "nouvelle.plusDeDetails")), "l'urgence d'une question est rangée")
        XCTAssertFalse(el(app, "nouvelle.urgente").exists, "plié, le groupe ne montre pas l'urgence")
        LancementCaptures.capturer("saisie-1-essentielle-question")
        // Déplier n'est PAS idempotent : une reprise replierait le groupe — un toucher, au
        // point commun (élément immobile), puis l'attente de l'effet (#282).
        app.toucher(el(app, "nouvelle.plusDeDetails"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.urgente")), "déplié, l'urgence se règle")
        LancementCaptures.capturer("saisie-2-plus-de-details")

        let panne = el(app, "nouvelle.categorie.panne")
        XCTAssertTrue(remonter(app, jusqua: panne), "la grille revient sous la barre de la feuille")
        app.toucher(panne, jusqua: app.elementRetenu("nouvelle.categorie.panne"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.urgente")), "l'urgence d'une panne est essentielle")
        // Le groupe se retire après le toucher : son absence s'attend, elle ne se lit pas
        // par `.exists` dans la foulée (vu rouge au poste chargé, 11/11/2026).
        XCTAssertTrue(el(app, "nouvelle.plusDeDetails").disparait(), "plus rien à ranger : pas de groupe")
        LancementCaptures.capturer("saisie-3-essentielle-panne")
    }

    func testEnCompleteToutEstASonRang() throws {
        let app = lancer(["-saisie", "complete"])
        nouvelle(app, categorie: "question")
        XCTAssertTrue(lu(app, "nouvelle.modeSaisie", contient: "Saisie complète"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.urgente")), "en Complète, l'urgence est à son rang")
        XCTAssertFalse(el(app, "nouvelle.plusDeDetails").exists)
        LancementCaptures.capturer("saisie-4-complete")
    }

    /// Ce que la feuille offre et dit suit ce que le serveur PERMET au compte (#105) : un
    /// résident n'a ni « Actualité » (en tête de la grille du conseil) ni la phrase du
    /// conseil ; le conseil a les deux.
    func testLaGrilleEtLaPhraseSuiventCeQueLeServeurPermet() throws {
        for (arguments, duConseil) in [(["-compte", "resident"], false), ([String](), true)] {
            let app = lancer(arguments)
            app.toucher(el(app, "affaires.nouvelle"))
            XCTAssertTrue(el(app, "nouvelle.categorie.panne").apparait(), "la grille est servie")
            // La grille est posée : « Actualité », sa première vignette, y est ou n'y est pas.
            XCTAssertEqual(el(app, "nouvelle.categorie.actualite").exists, duConseil, "réservée au conseil")
            XCTAssertTrue(app.amener(el(app, "nouvelle.depuisLeSite")))
            let phrase = duConseil ? "les affaires liées aussi" : "Le conseil syndical désigne"
            XCTAssertTrue(lu(app, "nouvelle.depuisLeSite", contient: phrase), "la phrase de ce compte")
            LancementCaptures.capturer(duConseil ? "saisie-6-grille-conseil" : "saisie-7-grille-resident")
            app.terminate()
        }
    }

    /// #129, #130 : « Qui la lira » attend la catégorie, puis dit ce que le serveur rend de
    /// la saisie ; le lieu posé par défaut se dit en clair, nommé par le serveur.
    func testQuiLaLiraEtLeLieuSontServis() throws {
        let app = lancer()
        app.toucher(el(app, "affaires.nouvelle"))
        XCTAssertTrue(el(app, "nouvelle.categorie.panne").apparait())
        XCTAssertTrue(app.amener(el(app, "nouvelle.quiLaLira")))
        XCTAssertTrue(lu(app, "nouvelle.quiLaLira", contient: "catégorie choisie"), "rien à demander sans catégorie")
        let panne = el(app, "nouvelle.categorie.panne")
        XCTAssertTrue(remonter(app, jusqua: panne), "la grille revient sous la barre de la feuille")
        app.toucher(panne, jusqua: app.elementRetenu("nouvelle.categorie.panne"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.lieuServi")))
        XCTAssertTrue(lu(app, "nouvelle.lieuServi", contient: "Toute la copropriété"), "le défaut, en clair")
        XCTAssertTrue(app.amener(el(app, "nouvelle.quiLaLira")))
        XCTAssertTrue(lu(app, "nouvelle.quiLaLira", contient: "Copropriétaires et locataires"), "la pastille servie")
        LancementCaptures.capturer("apercus-1-qui-la-lira")
    }

    func testLeChoixDuProfilVautAussitot() throws {
        let app = lancer()
        app.ouvrirLeProfil()
        let complete = el(app, "profil.saisie").buttons["Complète"]
        XCTAssertTrue(app.amener(complete), "le réglage est au Profil")
        XCTAssertTrue(el(app, "profil.saisie").buttons["Essentielle"].isSelected, "le défaut servi est coché")
        LancementCaptures.capturer("saisie-5-profil")
        app.toucher(complete)
        XCTAssertTrue(complete.isSelected, "le choix est retenu")

        ouvrirAffaires(app)
        nouvelle(app, categorie: "question")
        XCTAssertTrue(lu(app, "nouvelle.modeSaisie", contient: "Saisie complète"), "la feuille suit le Profil")
        XCTAssertTrue(app.amener(el(app, "nouvelle.urgente")))
    }
}
