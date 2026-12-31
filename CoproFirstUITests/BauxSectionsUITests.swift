// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La liste des baux se cherche et se plie par personne puis par lot (#906, `baux-sections.spec.ts` du
/// site). Les règles : `BauxEnListeTests` ; ici ce que l'écran montre, au conseil et au bailleur.
final class BauxSectionsUITests: XCTestCase {
    @MainActor
    private func ouvrirLeConseil(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        app.toucher(app.elementAcces("onglet.baux"), jusqua: app.elementAcces("acces.location.personne.5"), essais: 24)
        return app
    }

    @MainActor
    func testUneSeuleSectionEtUnSeulLotOuverts() throws {
        let app = ouvrirLeConseil()
        XCTAssertTrue(app.libelleAcces("Arrivant DU LOT 450").apparait())
        XCTAssertFalse(app.elementAcces("acces.location.lot.5").exists, "repliées à l'arrivée")
        LancementCaptures.capturer("cs-baux-sections-1-repliees")

        app.ouvrirLaPersonne(5)
        XCTAssertTrue(app.elementAcces("acces.location.lot.5").apparait())
        XCTAssertFalse(app.elementAcces("bail.terminer.5").exists, "deux lots : repliés")
        app.ouvrirLeLot(5)
        XCTAssertTrue(app.elementAcces("bail.terminer.5").apparait())
        app.ouvrirLeLot(6)
        XCTAssertTrue(app.elementAcces("bail.terminer.6").apparait())
        XCTAssertTrue(app.elementAcces("bail.terminer.5").disparait(), "un seul lot")
        LancementCaptures.capturer("cs-baux-sections-2-ouverte")

        app.ouvrirLaPersonne(3)
        XCTAssertTrue(app.elementAcces("acces.location.lot.6").disparait(), "une seule section")
        XCTAssertTrue(app.elementAcces("bail.terminer.3").apparait(), "son lot unique est ouvert")
    }

    @MainActor
    func testLaRechercheOuvreLaSeulePersonneTrouvee() throws {
        let app = ouvrirLeConseil()
        let recherche = app.elementAcces("acces.location.recherche")
        app.saisir("LOT 32\n", dans: recherche)
        XCTAssertTrue(app.elementAcces("acces.location.personne.5").disparait())
        XCTAssertTrue(app.elementAcces("acces.location.personne.3").disparait())
        XCTAssertTrue(app.elementAcces("bail.terminer.4").apparait(), "seule, et son lot : ouverts sans geste")
        LancementCaptures.capturer("cs-baux-sections-3-recherche")

        app.toucher(app.buttons["Effacer la recherche"], jusqua: app.elementAcces("acces.location.personne.5"))
        app.saisir("introuvable\n", dans: recherche)
        XCTAssertTrue(app.libelleAcces("Aucun bail ne correspond à cette recherche.").apparait())
        LancementCaptures.capturer("cs-baux-sections-4-rien")
    }

    /// Depuis le contrat 4.46.0, le conseil lit qui loue : sur la section, et sur chaque lot quand il diffère.
    @MainActor
    func testLeConseilLitQuiLoue() throws {
        let app = ouvrirLeConseil(["-contrat", "4.46.0"])
        let deux = "Bailleurs : Sacha EXEMPLE, Dominique EXEMPLE"
        XCTAssertTrue(app.elementDisant("acces.location.personne.5", deux).apparait())
        XCTAssertTrue(app.elementDisant("acces.location.personne.3", "Bailleur : Camille EXEMPLE").exists)
        XCTAssertTrue(app.elementDisant("acces.location.personne.4", "Bailleur non renseigné").exists)
        app.ouvrirLaPersonne(5)
        XCTAssertTrue(app.elementDisant("acces.location.lot.5", "Bailleur : Sacha EXEMPLE").apparait())
        XCTAssertTrue(app.elementDisant("acces.location.lot.6", "Bailleur : Dominique EXEMPLE").exists)
        LancementCaptures.capturer("cs-baux-sections-5-bailleurs")

        let recherche = app.elementAcces("acces.location.recherche")
        app.saisir("dominique\n", dans: recherche)
        XCTAssertTrue(app.elementAcces("acces.location.personne.3").disparait(), "la recherche porte sur le bailleur")
        XCTAssertTrue(app.elementAcces("acces.location.lot.5").exists, "la personne trouvée garde tous ses lots")
    }

    /// Une résidence plus ancienne ne le sert pas : l'écran n'en dit rien.
    @MainActor
    func testUneResidencePlusAncienneNeDitRienDuBailleur() throws {
        let app = ouvrirLeConseil()
        XCTAssertTrue(app.elementAcces("acces.location.personne.5").apparait())
        XCTAssertFalse(app.libelleAcces("Bailleur").exists)
        XCTAssertFalse(app.elementDisant("acces.location.personne.5", "Bailleur").exists)
    }

    /// Le bailleur a les mêmes sections, sans recherche.
    @MainActor
    func testLeBailleurPlieSansRecherche() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "bailleur"])
        // Sur iPad en plein écran, la barre latérale remplace les onglets (#221).
        let acces = UIDevice.current.userInterfaceIdiom == .pad
            ? app.elementAcces("barre.mon-lot") : app.tabBars.firstMatch.buttons["Accès"]
        app.toucher(acces, jusqua: app.elementAcces("onglet.location"))
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.elementAcces("acces.location.personne.3"))
        XCTAssertFalse(app.elementAcces("acces.location.recherche").exists)
        XCTAssertFalse(app.elementAcces("acces.location.lot.3").exists, "repliées à l'arrivée")
        app.ouvrirLaPersonne(3)
        XCTAssertTrue(app.elementAcces("bail.commenter.3").apparait())
        LancementCaptures.capturer("acces-location-sections")
    }
}

extension XCUIApplication {
    /// La personne dont le premier bail est `bail`, dépliée.
    @MainActor
    func ouvrirLaPersonne(_ bail: Int) { deplier(elementAcces("acces.location.personne.\(bail)")) }

    /// Le lot de ce bail, déplié : le seul d'une personne l'est déjà.
    @MainActor
    func ouvrirLeLot(_ bail: Int) { deplier(elementAcces("acces.location.lot.\(bail)")) }
}
