// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le cadre commun de l'Espace CS et du Paramétrage (`CadreAOnglets`) : au retour d'une fiche, l'onglet reste
/// retenu et la page reste défilée là où on l'a laissée. Au très grand texte, la ligne touchée n'est à l'écran
/// qu'après avoir défilé.
final class CadreAOngletsUITests: XCTestCase {
    @MainActor
    func testLEspaceCSGardeSonOngletEtSonDefilement() throws {
        let app = LancementCaptures.lancer(taille: .ax5)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        app.toucherLOnglet(app.elementAcces("onglet.fiches"), jusqua: app.elementAcces("fiches.recherche"))
        let personne = app.elementAcces("fiches.ligne.personne.12")
        XCTAssertTrue(app.amener(personne), "la personne est dans la liste")
        app.toucher(personne, jusqua: app.elementAcces("fiche.titre"))
        // Sur iPad en portrait, la fiche couvre la page, et la barre latérale a sa barre à elle, avant celle de la fiche :
        // son premier bouton la masque, il ne revient pas (#922).
        let barre = try XCTUnwrap(app.navigationBars.allElementsBoundByIndex.last, "la barre de la fiche")
        app.toucher(barre.buttons.firstMatch)
        XCTAssertTrue(personne.attendre("isHittable == true"), "la page est restée défilée sur la ligne")
        XCTAssertTrue(app.elementRetenu("onglet.fiches").exists, "l'onglet est resté retenu")
    }

    /// Au très grand texte, un onglet au long nom se lit en entier (#912) : plus large que l'écran, sa pastille ne
    /// tenait jamais dans sa rangée, et l'onglet ne se touchait pas par l'aide commune.
    @MainActor
    func testUnLongOngletTientDansSaRangeeAuTresGrandTexte() throws {
        let app = LancementCaptures.lancer(taille: .ax5)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let onglet = app.elementAcces("onglet.annuaire")
        app.toucherLOnglet(onglet)
        let cadre = try onglet.snapshot().frame
        // La fenêtre, jamais `app.frame` : sur le pliable ouvert, il rend l'écran debout sous une page couchée (#913).
        let fenetre = app.windows.firstMatch.frame
        XCTAssertTrue(fenetre.contains(cadre), "l'onglet \(cadre) dans la fenêtre \(fenetre)")
        LancementCaptures.capturer("onglet-long-ax5")
    }

    /// Les rubriques du site (#905) : toucher une rubrique ouvre son premier onglet et montre les siens, ceux des
    /// autres s'effacent ; « Sur le site », que l'app ajoute au Paramétrage, n'a pas de rangée d'onglets.
    @MainActor
    func testUneRubriqueOuvreSonPremierOngletEtMontreLesSiens() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "administrateur"])
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementRetenu("onglet.validations"))
        XCTAssertTrue(app.elementRetenu("rubrique.validations.courriels").exists, "la rubrique du premier onglet")
        LancementCaptures.capturer("rubriques-1-a-traiter")

        let lots = app.elementAcces("rubrique.fiches.baux.plan-lots")
        app.toucher(lots, jusqua: app.elementRetenu("onglet.fiches"))
        XCTAssertTrue(app.elementRetenu("rubrique.fiches.baux.plan-lots").exists, "la rubrique touchée est retenue")
        XCTAssertTrue(app.elementAcces("onglet.plan-lots").exists, "ses onglets se lisent dessous")
        XCTAssertFalse(app.elementAcces("onglet.validations").exists, "ceux d'une autre rubrique s'effacent")
        LancementCaptures.capturer("rubriques-2-lots-et-occupants")

        // Un onglet touché dans la rubrique la laisse ouverte.
        app.toucherLOnglet(app.elementAcces("onglet.baux"))
        XCTAssertTrue(app.elementRetenu("rubrique.fiches.baux.plan-lots").exists, "la rubrique reste ouverte")

        // Le Paramétrage : la rubrique « Sur le site » est l'onglet lui-même.
        app.ouvrirDansPlus("Admin", jusqua: app.elementRetenu("onglet.a_traiter"))
        app.toucher(app.elementAcces("rubrique.sur-le-site"), jusqua: app.elementAcces("site.chemin.audit_lots"))
        XCTAssertTrue(app.elementRetenu("rubrique.sur-le-site").exists)
        XCTAssertFalse(app.elementAcces("onglet.sur-le-site").exists, "aucune rangée ne redit son nom")
        XCTAssertFalse(app.elementAcces("onglet.a_traiter").exists)
        LancementCaptures.capturer("rubriques-3-sur-le-site")
    }

    @MainActor
    func testLeParametrageGardeSonOngletEtSonDefilement() throws {
        let app = LancementCaptures.lancer(taille: .ax5, arguments: ["-compte", "administrateur"])
        app.ouvrirDansPlus("Admin", jusqua: app.elementAcces("rubrique.maintenance"))
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateurs.recherche"))
        let compte = app.elementAcces("admin.utilisateur.15")
        // Onze glissés au très grand texte, la ligne du compte 12 disant aussi son ancien nom (#859).
        XCTAssertTrue(app.amener(compte, essais: 20), "le compte est dans la liste")
        app.toucher(compte, jusqua: app.elementAcces("admin.fiche.fermer"))
        app.toucherJusquaDisparition(app.elementAcces("admin.fiche.fermer"))
        XCTAssertTrue(compte.attendre("isHittable == true"), "la page est restée défilée sur la ligne")
        XCTAssertTrue(app.elementRetenu("onglet.utilisateurs").exists, "l'onglet est resté retenu")
    }
}
