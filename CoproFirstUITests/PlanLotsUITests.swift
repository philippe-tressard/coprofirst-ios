// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Plan des lots (#747) : le plan des niveaux, la recherche, la coupe et la fiche d'un lot.
final class PlanLotsUITests: XCTestCase {
    @MainActor
    private func ouvrirLePlan(_ arguments: [String], jusqua attendu: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        ouvrirLEspaceCS(app)
        app.toucherLOnglet(app.elementAcces("onglet.plan-lots"), jusqua: app.elementAcces(attendu))
        return app
    }

    /// « Plus » sur iPhone, la barre latérale sur iPad, comme `ouvrirLeProfil`.
    @MainActor
    private func ouvrirLEspaceCS(_ app: XCUIApplication) {
        let attendu = app.elementAcces("onglet.validations")
        guard UIDevice.current.userInterfaceIdiom == .pad else {
            return app.ouvrirDansPlus("Espace CS", jusqua: attendu)
        }
        app.toucher(app.elementAcces("barre.espace-cs"), jusqua: attendu)
    }

    @MainActor
    func testDuPlanDUnEtageALaCoupePuisALaFiche() throws {
        // Le bâtiment s'ouvre au plus près du sol (`departDe` du site) : ici le sous-sol, à égalité avec l'étage.
        let app = ouvrirLePlan(["-contrat", "4.12.0"], jusqua: "plan.dessin.1")
        app.toucher(app.elementAcces("planLots.etage.3"), jusqua: app.elementAcces("plan.dessin.3"))
        LancementCaptures.capturer("cs-plan-1-etage")

        app.toucher(app.elementAcces("planLots.residence"), jusqua: app.elementAcces("planLots.contour"))
        LancementCaptures.capturer("cs-plan-2-residence")

        app.toucher(app.libelleAcces("Coupe"), jusqua: app.elementAcces("planLots.case.15"))
        LancementCaptures.capturer("cs-plan-3-coupe")

        app.toucher(app.elementAcces("planLots.case.15"), jusqua: app.elementAcces("fiche.titre"))
        LancementCaptures.capturer("cs-plan-4-fiche")
    }

    @MainActor
    func testLaRechercheOuvreLeNiveauDuLotEtDitCeuxQuiNeSontPasDessines() throws {
        let app = ouvrirLePlan(["-contrat", "4.12.0"], jusqua: "plan.dessin.1")
        app.toucher(app.elementAcces("planLots.etage.3"), jusqua: app.elementAcces("plan.dessin.3"))
        let champ = app.elementAcces("planLots.recherche")
        app.saisir("lot 450", dans: champ)
        XCTAssertTrue(app.elementAcces("plan.dessin.1").apparait(), "la recherche mène au sous-sol")

        let effacement = String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3)
        app.saisir(effacement + "31", dans: app.elementAcces("planLots.recherche"))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS 'pas encore dessiné'")).firstMatch.apparait())
    }

    @MainActor
    func testDeLaFicheDUnLotAuPlanQuiLAllume() throws {
        // Depuis les Fiches, un lot pas dessiné : la coupe. Puis depuis le plan lui-même, un lot dessiné.
        let app = LancementCaptures.lancer(arguments: ["-contrat", "4.12.0"])
        ouvrirLEspaceCS(app)
        app.toucherLOnglet(
            app.elementAcces("onglet.fiches"), jusqua: app.elementAcces("fiches.ligne.personne.12"))
        app.toucher(app.elementAcces("fiches.ligne.personne.12"), jusqua: app.elementAcces("fiche.titre"))
        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.elementAcces("fiche.plan"))
        app.toucher(app.elementAcces("fiche.plan"), jusqua: app.elementAcces("planLots.case.31"))
        LancementCaptures.capturer("cs-plan-5-depuis-la-fiche")

        app.toucher(app.elementAcces("planLots.case.15"), jusqua: app.elementAcces("fiche.plan"))
        app.toucher(app.elementAcces("fiche.plan"), jusqua: app.elementAcces("plan.dessin.3"))
        LancementCaptures.capturer("cs-plan-6-lot-allume")
    }

    @MainActor
    func testUneResidenceQuiNeSertPasLePlanLeDit() throws {
        let app = ouvrirLePlan(["-contrat", "4.4.0"], jusqua: "planLots.plusTard")
        XCTAssertFalse(app.elementAcces("planLots.recherche").sonde())
    }
}
