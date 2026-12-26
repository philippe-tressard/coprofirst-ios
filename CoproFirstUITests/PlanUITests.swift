// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Où se trouve mon lot » (#747), sur l'API simulée : le dessin est muet, l'étage se lit par ses pièces.
extension AccesUITests {
    @MainActor
    func testOuSeTrouveMonLot() throws {
        let app = ouvrirAcces(["-contrat", "4.14.0"])
        let mien = app.elementAcces("plan.zone.31")
        app.toucher(mien, jusqua: app.elementAcces("plan.nomme"))
        XCTAssertTrue(mien.isSelected, "mon lot est celui mis en valeur")
        XCTAssertTrue(app.libelleAcces("Bât. A").exists, "le bâtiment et l'étage se lisent avant le dessin")
        app.capturerAcces("plan-1-mes-lots", dans: self)
        app.toucher(app.elementAcces("plan.agrandir"))
        XCTAssertTrue(app.elementAcces("plan.tout").attendre("isEnabled == true"), "agrandi, on revient au tout")
        app.capturerAcces("plan-2-agrandi", dans: self)
    }

    /// Sur « Ma fiche », le lot que personne n'a dessiné est nommé avant les plans.
    @MainActor
    func testMaFichePorteLesPlansDeMesLots() throws {
        let app = ouvrirAcces(["-contrat", "4.14.0"])
        app.toucher(app.elementAcces("onglet.fiche"), jusqua: app.elementAcces("fiche.titre"))
        app.toucher(app.elementAcces("plan.zone.31"), jusqua: app.elementAcces("plan.nomme"))
        XCTAssertTrue(app.elementAcces("plan.pasDessines").exists, "le lot 31 n'est pas dessiné")
        app.capturerAcces("plan-3-ma-fiche", dans: self)
    }

    @MainActor
    func testSansLaRoutePasDePlan() throws {
        let app = ouvrirAcces(["-contrat", "4.11.0"])
        XCTAssertTrue(app.libelleAcces("Escalier A").apparait())
        XCTAssertFalse(app.elementAcces("plan.dessin.3").sonde(), "la résidence ne sert pas le plan")
    }
}
