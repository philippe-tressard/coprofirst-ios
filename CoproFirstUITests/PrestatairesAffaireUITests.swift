// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Plusieurs prestataires par affaire (#181, coprofirst#2704), contre l'API simulée : la
/// fiche les dit un par ligne, ✏️ en ajoute et en retire selon le droit servi, et la carte
/// du Kanban montre le premier puis « +N ».
final class PrestatairesAffaireUITests: XCTestCase {
    private func lancer(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee"] + arguments
        app.launch()
        return app
    }

    /// A-0045, ouverte depuis sa carte du fil.
    @MainActor
    private func ouvrirA0045() -> XCUIApplication {
        let app = lancer(["-ecran", "fil"])
        let carte = app.elementAcces("fil.ticket_mis_a_jour:45")
        XCTAssertTrue(carte.apparait())
        app.amener(carte)
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0045"))
        return app
    }

    /// L'entrée `nom` du menu « Ajouter » : par son libellé (le menu du système ne fait pas toujours
    /// descendre les identifiants), jamais la ligne `ligne` qu'elle ajoute, au même libellé (#685).
    @MainActor
    private func choix(_ app: XCUIApplication, _ nom: String, ajoute ligne: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND identifier != %@", nom, ligne)).firstMatch
    }

    /// A-0045 est servie à la forme du contrat 1.28.0 avec deux prestataires ; le conseil
    /// retire le second, ajoute un troisième, et la fiche relue le montre.
    @MainActor
    func testLeConseilRetireEtAjouteUnPrestataire() throws {
        let app = ouvrirA0045()
        XCTAssertTrue(
            app.elementDisant(
                "affaire.intervenant", "Intervenants : Ascenseurs du Parc (fictif), Contrôles Sécurité Exemple"
            ).exists, "une ligne par prestataire, lue d'un bloc")

        app.ouvrirModificationAffaire()
        let enregistrer = app.buttons["modifier.enregistrer"]
        XCTAssertTrue(enregistrer.apparait())
        app.retirerPrestataire(2)
        XCTAssertTrue(app.elementAcces("modifier.prestataire.2").disparait())
        XCTAssertTrue(enregistrer.isEnabled, "la liste a changé : elle part")

        let ajouter = app.elementAcces("modifier.prestataires.ajouter")
        XCTAssertTrue(app.amener(ajouter))
        // « Ajouter » ne propose que ceux qui n'y sont pas : Eaux de la Ville, choisi, y paraît.
        let eaux = "modifier.prestataire.3"
        app.choisir(
            choix(app, "Eaux de la Ville (fictif)", ajoute: eaux), dans: ajouter, jusqua: app.elementAcces(eaux))
        app.capturerAcces("prestataires-modifier", dans: self)
        app.toucher(enregistrer)

        XCTAssertTrue(
            app.elementDisant(
                "affaire.intervenant", "Intervenants : Ascenseurs du Parc (fictif), Eaux de la Ville (fictif)"
            ).apparait(), "la fiche relue dit la nouvelle liste")
        app.capturerAcces("prestataires-fiche", dans: self)
    }

    /// Un choix PERDU se reprend (#685), et ne s'ajoute qu'une fois : sans effet, le menu resté
    /// ouvert, il se retouche ; le menu refermé sans choix, il se rouvre. Sur l'iPad, le choix
    /// d'« Ajouter » est parti sans effet (PR #684, run 50211435741) ; ici, la perte est provoquée.
    @MainActor
    func testUnChoixPerduSeReprendSansDoublon() throws {
        let app = ouvrirA0045()
        app.ouvrirModificationAffaire()
        let ajouter = app.elementAcces("modifier.prestataires.ajouter")
        XCTAssertTrue(app.amener(ajouter))
        let eaux = "modifier.prestataire.3", facades = "modifier.prestataire.4"
        app.choisir(
            choix(app, "Eaux de la Ville (fictif)", ajoute: eaux), dans: ajouter, jusqua: app.elementAcces(eaux),
            perte: .sansEffet)
        // Le menu HORS de l'arbre (#713) : la ligne ajoutée l'a poussé sous l'écran, et la liste ne
        // crée pas ce qu'elle n'affiche pas. En CI (main 42da201, 60e847c), le choix suivant lisait
        // alors le menu absent : « Failed to get matching snapshot ». Provoqué ici, en haut de la feuille.
        Attente.repeter(auPlus: 8, tantQue: ajouter.exists) { app.swipeDown(velocity: .slow) }
        XCTAssertFalse(ajouter.exists, "le menu hors de l'arbre, comme en CI")
        app.choisir(
            choix(app, "Peinture & Façades Exemple", ajoute: facades), dans: ajouter,
            jusqua: app.elementAcces(facades), perte: .menuReferme(hors: app.navigationBars["Modifier"]))
        for ligne in [eaux, facades] {
            XCTAssertEqual(
                app.descendants(matching: .any).matching(identifier: ligne).count, 1, "\(ligne) ajouté une seule fois")
        }
    }

    /// Un résident garde le crayon de son affaire (A-0041), sans le droit servi sur les
    /// prestataires : la section n'est pas offerte.
    @MainActor
    func testSansLeDroitServiPasDeSectionPrestataires() throws {
        let app = lancer(["-ecran", "fil", "-compte", "resident"])
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        app.ouvrirModificationAffaire()
        XCTAssertTrue(app.buttons["modifier.enregistrer"].apparait())
        XCTAssertFalse(app.amener(app.elementAcces("modifier.prestataires.ajouter"), essais: 4))
    }

    /// La carte du Kanban montre le premier prestataire et « +1 » ; VoiceOver lit les deux.
    @MainActor
    func testLaCarteDuKanbanDitLePremierEtPlusN() throws {
        let app = lancer(["-ecran", "affaires"])
        // L'écran s'ouvre sur la barre : le menu Affaires d'abord, comme AffairesUITests.
        // L'onglet Kanban, une fois la liste chargée.
        let ongletAffaires = app.descendants(matching: .any)["Dossiers"].firstMatch
        let onglet = app.descendants(matching: .any)["Kanban"].firstMatch
        app.toucher(ongletAffaires, jusqua: onglet)
        app.toucher(onglet, jusqua: app.elementAcces("kanban.colonne.cs"))
        // « Chez le prestataire » est une colonne à droite : on y va.
        let carte = app.elementAcces("kanban.carte.A-0040")
        XCTAssertTrue(app.amenerDansSaRangee(carte, par: app.elementAcces("kanban.colonne.cs")))
        XCTAssertTrue(
            app.elementDisant("kanban.carte.A-0040", "Ascenseurs du Val, Dépannages Exemple").exists,
            "la liste entière au libellé")
        app.capturerAcces("prestataires-kanban", dans: self)
    }
}
