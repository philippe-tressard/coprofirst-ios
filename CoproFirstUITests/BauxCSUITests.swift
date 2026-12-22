// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Baux (#744, coprofirst#3918), contre l'API simulée (un compte du conseil) : le conseil
/// enregistre un arrivant puis termine un bail sans bailleur quand la résidence sert le contrat 3.19.0
/// (`-contrat`, #723) ; au-dessous, il lit tous les baux sans geste. Venus de « Mes lots & accès »,
/// où le conseil les tenait avant #744.
final class BauxCSUITests: XCTestCase {
    @MainActor
    private func ouvrirLesBaux(_ arguments: [String] = [], jusqua attendu: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        let validations = app.elementAcces("onglet.validations")
        app.ouvrirDansPlus("Espace CS", jusqua: validations)
        // L'onglet est hors de l'écran, à droite : `toucher` fait glisser la rangée (#183).
        app.toucher(app.elementAcces("onglet.baux"), jusqua: app.libelleAcces(attendu))
        return app
    }

    @MainActor
    func testLeConseilEnregistreUnArrivantPuisTermineUnBail() throws {
        let app = ouvrirLesBaux(["-contrat", "3.19.0"], jusqua: "Arrivant DU LOT 450")
        LancementCaptures.capturer("cs-baux-1-tous-les-baux")

        let lot = app.elementAcces("arrivant.lot.31")
        app.toucher(app.elementAcces("baux.arrivant.nouveau"), jusqua: lot)
        // La feuille s'ouvre à mi-hauteur : la liste est paresseuse, le locataire n'existe pas encore
        // sous les lots. On la tire vers le haut, comme un doigt, avant de saisir.
        let poignee = app.buttons["Poignée de feuille"]
        XCTAssertTrue(poignee.apparait(), "la poignée de la feuille")
        poignee.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)))
        app.toucher(lot)
        let nom = app.elementAcces("arrivant.nom")
        app.toucher(nom)
        nom.typeText("Inventé")
        LancementCaptures.capturer("cs-baux-2-nouvel-arrivant")
        app.toucher(app.elementAcces("arrivant.enregistrer"), jusqua: app.libelleAcces("Bail créé"))
        XCTAssertTrue(app.libelleAcces("INVENTÉ").apparait(), "le locataire entre, la liste est relue")

        let terminer = app.elementAcces("bail.terminer.5")
        app.toucher(terminer, jusqua: app.elementAcces("bail.terminer.confirmer"))
        app.toucher(app.elementAcces("bail.terminer.confirmer"))
        XCTAssertTrue(terminer.disparait(), "le bail terminé n'est plus en cours")
    }

    @MainActor
    func testSousLaPorteLeConseilLitLesBauxSansLesGerer() throws {
        let app = ouvrirLesBaux(jusqua: "Locataire DU LOT 31")
        XCTAssertFalse(app.elementAcces("baux.arrivant.nouveau").exists)
        XCTAssertFalse(app.elementAcces("bail.terminer.5").exists)
        XCTAssertFalse(app.libelleAcces("Arrivant DU LOT 450").exists, "sans bailleur : absent au plancher")
    }
}
