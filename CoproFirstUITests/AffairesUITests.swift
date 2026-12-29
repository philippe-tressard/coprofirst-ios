// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le menu Affaires contre l'API simulée (un compte du conseil syndical) : Liste,
/// Kanban, Archives et « Nouvelle affaire ».
///
/// `CAPTURES_AFFAIRES` (passé par `TEST_RUNNER_CAPTURES_AFFAIRES`) : le dossier où
/// chaque étape dépose sa capture — celles de la PR.
final class AffairesUITests: XCTestCase {
    @MainActor
    private func lancer(taille: LancementCaptures.Taille? = nil) -> XCUIApplication {
        let app = LancementCaptures.lancer(ecran: "affaires", taille: taille)
        let ongletAffaires = app.descendants(matching: .any)["Dossiers"].firstMatch
        app.toucherLOnglet(ongletAffaires, jusqua: element("affaires.nouvelle", dans: app))
        return app
    }

    /// Un élément par son identifiant, QUEL QUE SOIT SON TYPE : un même contrôle n'a pas
    /// le même type d'accessibilité sous iOS 26.5 (CI) et 27.2 (poste) — leçon de #12.
    private func element(_ identifiant: String, dans app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifiant).firstMatch
    }

    /// Un contrôle de cet identifiant est-il désactivé ? Sous iOS 26.5, le premier élément
    /// qui porte l'identifiant d'un bouton de barre est un conteneur (« Other ») toujours
    /// actif : on interroge TOUS les éléments de l'identifiant, quel que soit leur type.
    private func desactive(_ identifiant: String, dans app: XCUIApplication) -> Bool {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", identifiant))
            .firstMatch.exists
    }

    private func capturer(_ nom: String) {
        guard let dossier = ProcessInfo.processInfo.environment["CAPTURES_AFFAIRES"] else { return }
        let donnees = XCUIScreen.main.screenshot().pngRepresentation
        try? donnees.write(to: URL(fileURLWithPath: dossier).appendingPathComponent("\(nom).png"))
    }

    /// Aux très grandes tailles de texte, le champ est plus bas que l'écran.
    @MainActor
    func testLesTroisOngletsEtLaCreation() throws {
        let app = lancer()
        let carte = element("affaires.carte.A-0041", dans: app)
        XCTAssertTrue(carte.apparait())
        XCTAssertFalse(element("affaires.carte.A-0022", dans: app).exists, "une archivée n'est pas dans la Liste")
        capturer("1-liste")

        // Les trois onglets, trouvés par leur libellé : nommés `onglet…`, le juge les voit (#340).
        let ongletKanban = app.descendants(matching: .any)["Kanban"].firstMatch
        app.toucherLOnglet(ongletKanban, jusqua: element("kanban.colonne.cs", dans: app))
        XCTAssertTrue(element("kanban.colonne.cs", dans: app).apparait())
        XCTAssertTrue(element("kanban.carte.A-0035", dans: app).exists, "« Ouvert » se range dans la colonne CS")
        capturer("2-kanban")

        let ongletArchives = app.descendants(matching: .any)["Archives"].firstMatch
        app.toucherLOnglet(ongletArchives, jusqua: element("archives.carte.A-0022", dans: app))
        XCTAssertTrue(element("archives.carte.A-0022", dans: app).apparait())
        capturer("3-archives")

        let ongletListe = app.descendants(matching: .any)["Liste"].firstMatch
        app.toucherLOnglet(ongletListe, jusqua: carte)
        let panne = element("nouvelle.categorie.panne", dans: app)
        app.toucher(element("affaires.nouvelle", dans: app), jusqua: panne)
        XCTAssertTrue(panne.apparait())
        XCTAssertTrue(desactive("nouvelle.envoyer", dans: app), "rien n'est saisi : Envoyer est désactivé")
        app.toucher(panne, jusqua: app.elementRetenu("nouvelle.categorie.panne"))
        capturer("4-categories")
        let titre = element("nouvelle.titre", dans: app)
        app.amener(titre)
        app.saisir("Porte du local vélos bloquée", dans: titre)
        let description = element("nouvelle.description", dans: app)
        app.amener(description)
        app.saisir("La serrure ne tourne plus depuis ce matin.", dans: description)
        capturer("5-saisie")
        XCTAssertFalse(desactive("nouvelle.envoyer", dans: app), "titre et description saisis : Envoyer s'active")
        app.toucher(element("nouvelle.envoyer", dans: app))
        XCTAssertTrue(
            element("affaires.carte.A-0042", dans: app).apparait(),
            "l'affaire créée paraît dans la Liste, après les épinglées (#701)")
        capturer("6-creee")
    }

    @MainActor
    func testUneCarteOuvreSonDetail() throws {
        let app = lancer()
        let carte = element("affaires.carte.A-0041", dans: app)
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        // Qui la lit, telle que servie (#129) : dans l'en-tête, chargée avec le détail.
        XCTAssertTrue(element("lecture.detail", dans: app).exists, "la phrase de la pastille servie")
    }

    @MainActor
    func testLeFiltreSuiviNeGardeQueSonEtat() throws {
        let app = lancer()
        XCTAssertTrue(element("affaires.carte.A-0041", dans: app).apparait())
        let resolues = element("affaires.suivi.résolu", dans: app)
        XCTAssertTrue(resolues.apparait())
        app.toucher(resolues)  // hors de l'écran à droite : `toucher` fait glisser la rangée (#183)
        XCTAssertTrue(element("affaires.carte.A-0031", dans: app).apparait())
        XCTAssertFalse(element("affaires.carte.A-0041", dans: app).exists, "un dossier chez le syndic sort")
        XCTAssertFalse(element("affaires.carte.A-0022", dans: app).exists, "une résolue archivée reste aux Archives")
    }

    /// La rangée reconstruite repart de son début : la pastille retenue, hors de l'écran à ce texte, y revient
    /// (#888). La précondition le prouve : sans elle, une rangée qui tient à l'écran ne disait rien.
    @MainActor
    func testLaPastilleRetenueRevientALEcran() throws {
        let app = lancer(taille: .ax5)
        let resolues = element("affaires.suivi.résolu", dans: app)
        XCTAssertTrue(resolues.apparait())
        XCTAssertFalse(app.windows.firstMatch.frame.contains(resolues.frame), "hors champ au départ")
        app.toucher(resolues)
        let carte = element("affaires.carte.A-0031", dans: app)
        XCTAssertTrue(carte.apparait())

        let ongletKanban = app.descendants(matching: .any)["Kanban"].firstMatch
        app.toucherLOnglet(ongletKanban, jusqua: element("kanban.colonne.cs", dans: app))
        let ongletListe = app.descendants(matching: .any)["Liste"].firstMatch
        app.toucherLOnglet(ongletListe, jusqua: carte)
        XCTAssertTrue(resolues.apparait())
        XCTAssertTrue(app.windows.firstMatch.frame.contains(resolues.frame), "\(resolues.frame)")
    }

    /// 📌 Les épinglées sous le bandeau « Épinglé », en tête (#701, coprofirst#3713) : un dossier
    /// urgent et une actualité reçue après un dossier non épinglé. Le reste après eux, quelle
    /// que soit la position reçue : `lesEpingleesPassentEnTeteHorsDUneRecherche`.
    @MainActor
    func testLesEpingleesSeRangentSousLeBandeau() throws {
        let app = lancer()
        let rangees = [
            element("affaires.epingle", dans: app), element("affaires.carte.A-0041", dans: app),
            element("affaires.carte.A-0039", dans: app),
        ]
        for rangee in rangees { XCTAssertTrue(rangee.apparait()) }
        let hauts = rangees.map { (try? $0.snapshot())?.frame.minY ?? -1 }
        XCTAssertFalse(hauts.contains(-1), "chaque cadre se lit : \(hauts)")
        XCTAssertEqual(hauts, hauts.sorted(), "le bandeau, puis les deux épinglées dans leur ordre : \(hauts)")
    }

    /// ⌘N au clavier matériel : « Nouvelle affaire » s'ouvre comme d'un toucher (#223).
    @MainActor
    func testCommandeNOuvreUneNouvelleAffaire() throws {
        let app = lancer()
        XCTAssertTrue(element("affaires.nouvelle", dans: app).apparait())
        // Jusqu'à la saisie (#589) : sous charge, ⌘N envoyé une fois se perdait.
        app.toucheClavier("n", .command, jusqua: element("nouvelle.categorie.panne", dans: app))
    }
}
