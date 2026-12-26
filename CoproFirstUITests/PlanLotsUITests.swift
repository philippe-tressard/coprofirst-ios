// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Plan des lots (#747) : le plan des niveaux, la recherche, la coupe et la fiche d'un lot.
final class PlanLotsUITests: XCTestCase {
    @MainActor
    private func ouvrirLePlan(_ arguments: [String] = [], jusqua attendu: String) -> XCUIApplication {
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
        let app = ouvrirLePlan(jusqua: "plan.dessin.1")
        app.toucher(app.elementAcces("planLots.etage.3"), jusqua: app.elementAcces("plan.dessin.3"))
        LancementCaptures.capturer("cs-plan-1-etage")

        app.toucher(app.elementAcces("planLots.residence"), jusqua: app.elementAcces("planLots.contour"))
        LancementCaptures.capturer("cs-plan-2-residence")

        app.toucher(app.libelleAcces("Coupe"), jusqua: app.elementAcces("planLots.case.15"))
        LancementCaptures.capturer("cs-plan-3-coupe")
        // Les photos d'un sous-sol se déplient : aucune n'est lue avant.
        XCTAssertFalse(app.elementAcces("pieces.photo.0").exists)
        app.toucher(app.libelleAcces("Photos de Sous-sol 2"), jusqua: app.elementAcces("pieces.photo.0"))
        LancementCaptures.capturer("cs-plan-3b-photos")

        app.toucher(app.elementAcces("planLots.case.15"), jusqua: app.elementAcces("fiche.titre"))
        LancementCaptures.capturer("cs-plan-4-fiche")
    }

    @MainActor
    func testLaRechercheOuvreLeNiveauDuLotEtDitCeuxQuiNeSontPasDessines() throws {
        let app = ouvrirLePlan(jusqua: "plan.dessin.1")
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
        let app = LancementCaptures.lancer(arguments: [])
        ouvrirLEspaceCS(app)
        app.toucherLOnglet(
            app.elementAcces("onglet.fiches"), jusqua: app.elementAcces("fiches.ligne.personne.12"))
        app.toucher(app.elementAcces("fiches.ligne.personne.12"), jusqua: app.elementAcces("fiche.titre"))
        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.elementAcces("fiche.plan"))
        app.toucher(app.elementAcces("fiche.plan"), jusqua: app.elementAcces("planLots.case.31"))
        LancementCaptures.capturer("cs-plan-5-depuis-la-fiche")

        app.toucher(app.elementAcces("planLots.case.15"), jusqua: app.elementAcces("fiche.plan"))
        app.toucher(app.elementAcces("fiche.plan"), jusqua: app.elementAcces("plan.dessin.3"))
        XCTAssertTrue(app.elementAcces("plan.nomme").apparait(), "le lot demandé est nommé, sans le toucher")
        XCTAssertTrue(app.elementAcces("plan.tout").isEnabled, "sa petite forme s'ouvre agrandie")
        LancementCaptures.capturer("cs-plan-6-lot-allume")
    }

    @MainActor
    func testAuGrandTexteLaCoupeDefileJusquAuLotDemande() throws {
        // Le titre, les onglets et la recherche remplissent l'écran : la case est plus bas.
        let app = LancementCaptures.lancer(taille: .ax5, arguments: [])
        ouvrirLEspaceCS(app)
        app.toucherLOnglet(app.elementAcces("onglet.fiches"), jusqua: app.elementAcces("fiches.recherche"))
        // La liste ne se construit qu'en défilant jusqu'à elle.
        let personne = app.elementAcces("fiches.ligne.personne.12")
        XCTAssertTrue(app.amener(personne), "la personne du lot 31 est dans la liste")
        app.toucher(personne, jusqua: app.elementAcces("fiche.titre"))
        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.elementAcces("fiche.plan"))
        app.toucher(app.elementAcces("fiche.plan"), jusqua: app.elementAcces("planLots.case.31"))
        let case31 = app.elementAcces("planLots.case.31")
        XCTAssertTrue(case31.attendre("isHittable == true"), "la case du lot demandé est à l'écran")
        LancementCaptures.capturer("cs-plan-7-defile")
    }
}
