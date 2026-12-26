// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Rendre un lot, le retirer, commenter un bail (#820, coprofirst#4055), contre l'API simulée au contrat 4.18.0 : le
/// geste joué, et l'état qui reste — la carte partie, le mot dans l'historique.
final class RetourDeLotUITests: XCTestCase {
    @MainActor
    private func ouvrir(_ compte: String, contrat: String = "4.18.0", jusqua: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: ["-compte", compte, "-contrat", contrat, "-avis-durable"])
        let page = app.elementAcces("onglet.lots")
        app.toucher(app.tabBars.firstMatch.buttons["Accès"], jusqua: page)
        XCTAssertTrue(app.elementAcces(jusqua).apparait())
        return app
    }

    /// La place louée sans bail, rendue avec son motif : elle quitte la page, et son mot se lit dans les lots rendus.
    @MainActor
    func testLeLocataireRendUnLotSansBail() throws {
        let app = ouvrir("locataire", jusqua: "lot.rendre.refus.15")
        XCTAssertFalse(app.elementAcces("lot.rendre.15").exists, "le logement ne se rend pas d'ici")
        LancementCaptures.capturer("retour-1-refus")
        let rendre = app.elementAcces("lot.rendre.460")
        XCTAssertTrue(app.amener(rendre), "à côté de ses baux")
        XCTAssertFalse(app.elementAcces("lots.rendus").exists, "rien n'est encore rendu")
        LancementCaptures.capturer("retour-2-loue-sans-bail")

        let motif = app.elementAcces("retour.motif.jamais_remis")
        app.toucher(rendre, jusqua: motif)
        XCTAssertTrue(app.elementAcces("retour.manque").apparait(), "ce qui manque se dit, sans défiler")
        app.toucher(motif)
        XCTAssertTrue(app.elementAcces("retour.manque").disparait())
        app.saisir("Clés jamais reçues", dans: app.elementAcces("retour.commentaire"))
        LancementCaptures.capturer("retour-3-feuille")
        app.toucher(app.elementAcces("retour.envoyer"))
        XCTAssertTrue(app.libelleAcces("Lot rendu à votre propriétaire").apparait())
        XCTAssertTrue(rendre.disparait(), "la place n'est plus à lui")

        let rendus = app.elementAcces("lots.rendus")
        XCTAssertTrue(app.amener(rendus))
        app.deplier(rendus)
        XCTAssertTrue(app.elementDisant("bail.geste", "Clés jamais reçues").apparait())
        LancementCaptures.capturer("retour-4-lots-rendus")
    }

    /// Le commentaire s'ouvre dans l'historique de son bail, replié jusque-là.
    @MainActor
    func testUnCommentaireOuvreLHistorique() throws {
        let app = ouvrir("locataire", jusqua: "bail.commenter.3")
        let champ = app.elementAcces("retour.commentaire")
        app.toucher(app.elementAcces("bail.commenter.3"), jusqua: champ)
        app.saisir("Vu ensemble", dans: champ)
        app.toucher(app.elementAcces("retour.envoyer"))
        XCTAssertTrue(app.elementDisant("bail.geste", "Vu ensemble").apparait(), "ouvert, relu")
        LancementCaptures.capturer("retour-5-commentaire")
    }

    /// Le bailleur retire à qui n'a pas de bail : le lot redevient vacant, et le retrait se lit aux Archives.
    @MainActor
    func testLeBailleurRetireUnLocataireSansBail() throws {
        let app = ouvrir("bailleur", jusqua: "onglet.location")
        let retirer = app.elementAcces("lot.retirer.417.82")
        XCTAssertTrue(app.amener(retirer))
        LancementCaptures.capturer("retour-6-sans-bail")
        let envoyer = app.elementAcces("retour.envoyer")
        app.toucher(retirer, jusqua: envoyer)
        XCTAssertTrue(app.elementDisant("retour.question", "Locataire DU LOT 417").exists)
        LancementCaptures.capturer("retour-7-retirer")
        app.toucher(envoyer)
        XCTAssertTrue(retirer.disparait())

        let rendus = app.elementAcces("lots.rendus")
        // Sous la barre du haut : passée dessous, la rangée se dit touchable et ne défile plus (#499).
        XCTAssertTrue(
            app.amener(app.elementAcces("onglet.lots"), sous: app.navigationBars.firstMatch),
            "la rangée des onglets, en haut de la page")
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.elementAcces("bail.commenter.3"))
        XCTAssertFalse(rendus.exists, "aux Archives seulement")
        app.toucher(app.libelleAcces("📁 Archives"), jusqua: rendus)
        app.deplier(rendus)
        XCTAssertTrue(app.elementDisant("bail.geste", "Lot retiré au locataire").apparait())
        LancementCaptures.capturer("retour-8-archives")
    }

    /// Sous le contrat 4.18.0, la page reste celle d'avant.
    @MainActor
    func testSousLaPorteAucunGeste() throws {
        let app = ouvrir("locataire", contrat: "4.5.0", jusqua: "bail.gestes.3")
        XCTAssertFalse(app.elementAcces("bail.commenter.3").exists)
        XCTAssertFalse(app.elementAcces("lot.rendre.refus.15").exists)
    }
}
