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
        let onglet = app.descendants(matching: .any)["Dossiers"].firstMatch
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
        let vignette = el(app, "nouvelle.categorie.\(categorie)")
        app.toucher(el(app, "affaires.nouvelle"), jusqua: vignette)
        // Choisir est idempotent : repris jusqu'à la vignette retenue (#282).
        app.toucher(vignette, jusqua: app.elementRetenu("nouvelle.categorie.\(categorie)"))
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
        XCTAssertTrue(
            app.amener(panne, sous: app.navigationBars["Nouveau dossier"]), "la grille revient sous la barre (#498)")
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
            app.toucher(el(app, "affaires.nouvelle"), jusqua: el(app, "nouvelle.categorie.panne"))
            // La grille est posée : « Actualité », sa première vignette, y est ou n'y est pas.
            XCTAssertEqual(el(app, "nouvelle.categorie.actualite").exists, duConseil, "réservée au conseil")
            XCTAssertTrue(app.amener(el(app, "nouvelle.depuisLeSite")))
            let phrase = duConseil ? "les dossiers liés aussi" : "Le conseil syndical désigne"
            XCTAssertTrue(lu(app, "nouvelle.depuisLeSite", contient: phrase), "la phrase de ce compte")
            LancementCaptures.capturer(duConseil ? "saisie-6-grille-conseil" : "saisie-7-grille-resident")
            app.terminate()
        }
    }

    /// #129, #130 : « Qui la lira » attend la catégorie, puis dit ce que le serveur rend de
    /// la saisie ; le lieu posé par défaut se dit en clair, nommé par le serveur.
    func testQuiLaLiraEtLeLieuSontServis() throws {
        let app = lancer()
        app.toucher(el(app, "affaires.nouvelle"), jusqua: el(app, "nouvelle.categorie.panne"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.quiLaLira")))
        XCTAssertTrue(lu(app, "nouvelle.quiLaLira", contient: "catégorie choisie"), "rien à demander sans catégorie")
        let panne = el(app, "nouvelle.categorie.panne")
        XCTAssertTrue(
            app.amener(panne, sous: app.navigationBars["Nouveau dossier"]), "la grille revient sous la barre (#498)")
        app.toucher(panne, jusqua: app.elementRetenu("nouvelle.categorie.panne"))
        XCTAssertTrue(app.amener(el(app, "nouvelle.lieuServi")))
        XCTAssertTrue(lu(app, "nouvelle.lieuServi", contient: "Toute la copropriété"), "le défaut, en clair")
        XCTAssertTrue(app.amener(el(app, "nouvelle.quiLaLira")))
        XCTAssertTrue(lu(app, "nouvelle.quiLaLira", contient: "Copropriétaires et locataires"), "la pastille servie")
        LancementCaptures.capturer("apercus-1-qui-la-lira")
    }

    /// Défiler depuis une vignette ne choisit pas sa catégorie, même quand l'app se fige sous le doigt
    /// (#801) : le glissé et le relevé lui arrivaient ensemble, la feuille défilait et la vignette prenait.
    func testDefilerSousUnGelNeChoisitPasDeCategorie() throws {
        try saufSurIPad()
        let app = lancer(["-gel", "400:1000"])
        app.toucher(el(app, "affaires.nouvelle"), jusqua: el(app, "nouvelle.categorie.nuisance"))
        defilerSousLeGel(app, depuis: "nouvelle.categorie.nuisance")
        XCTAssertFalse(app.elementRetenu("nouvelle.categorie.nuisance").exists, "défiler n'est pas choisir")

        // Un toucher voulu, l'app figée de même, choisit au PREMIER essai : pas de `jusqua:`, qui rejouerait.
        app.toucher(el(app, "nouvelle.categorie.nuisance"))
        XCTAssertTrue(app.elementRetenu("nouvelle.categorie.nuisance").apparait(), "un toucher choisit")
        defilerSousLeGel(app, depuis: "nouvelle.categorie.question", vers: 150)
        XCTAssertFalse(app.elementRetenu("nouvelle.categorie.question").exists, "un choix fait ne bouge pas")
    }

    /// Le même geste dans « Modifier », où il rendait « Enregistrer » actif (main 8feda83, #776).
    func testDefilerSousUnGelNeModifiePasLeDossier() throws {
        try saufSurIPad()
        let app = LancementCaptures.lancer(ecran: "fil", arguments: ["-gel", "400:1000"])
        let carte = el(app, "fil.ticket_mis_a_jour:45")
        XCTAssertTrue(carte.apparait())
        app.amener(carte)
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0045"))
        app.ouvrirModificationAffaire()
        XCTAssertTrue(el(app, "modifier.enregistrer").apparait())
        defilerSousLeGel(app, depuis: "nouvelle.categorie.nuisance")
        XCTAssertNil(app.modificationChangee("au défilement parti d'une vignette"))
        app.toucher(el(app, "nouvelle.categorie.nuisance"))
        XCTAssertTrue(app.elementRetenu("nouvelle.categorie.nuisance").apparait(), "un toucher choisit")
        XCTAssertNotNil(app.modificationChangee("au toucher"), "un changement voulu se lit")
    }

    /// Sur l'iPad, la feuille figée ne défile pas et ne choisit rien, même sans la garde : 8 gels sur 8 au
    /// simulateur iOS 26.5, le 25/12/2026 (#801). Le geste n'y prouverait rien.
    private func saufSurIPad() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "le défaut ne s'y produit pas (#801)")
    }

    /// Le doigt posé sur `vignette`, tenu jusque dans le gel, puis glissé de `ecart` points et relevé
    /// avant le réveil de l'app. Prouve que l'app s'est figée et que la feuille a défilé.
    private func defilerSousLeGel(_ app: XCUIApplication, depuis vignette: String, vers ecart: CGFloat = -208) {
        let element = el(app, vignette)
        XCTAssertTrue(element.apparait())
        let avant = element.frame.minY
        let depart = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        depart.press(
            forDuration: 0.6, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: ecart)),
            withVelocity: 500, thenHoldForDuration: 0)
        XCTAssertTrue(app.windows.matching(identifier: "gel.joue").firstMatch.apparait(), "l'app s'est figée")
        XCTAssertTrue(element.exists, "\(vignette) encore à l'écran")
        XCTAssertGreaterThan(abs(element.frame.minY - avant), 100, "la feuille a défilé")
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
