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
        app.toucher(app.navigationBars.buttons.firstMatch)
        XCTAssertTrue(personne.attendre("isHittable == true"), "la page est restée défilée sur la ligne")
        XCTAssertTrue(app.elementRetenu("onglet.fiches").exists, "l'onglet est resté retenu")
    }

    @MainActor
    func testLeParametrageGardeSonOngletEtSonDefilement() throws {
        let app = LancementCaptures.lancer(taille: .ax5, arguments: ["-compte", "administrateur"])
        app.ouvrirDansPlus("Admin", jusqua: app.elementAcces("onglet.maintenance"))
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
