// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La Fiche et le Carnet d'entretien en bandeaux (#936), sur l'API simulée (un compte du conseil syndical).
final class BandeauxResidenceUITests: XCTestCase {
    private func lien(_ chemin: String) -> [String] { ["-lien", "https://tilleuls.example.com\(chemin)"] }

    /// Tous pliés à l'arrivée, un seul ouvert à la fois, chacun son compte ; l'identité reste ouverte.
    @MainActor
    func testLaFicheSePlieEtUnSeulBandeauSOuvre() throws {
        let app = LancementCaptures.lancer(arguments: lien("/residence"))
        XCTAssertTrue(app.staticTexts["AA0-000-000"].apparait(), "l'identité, toujours ouverte")
        let regles = app.elementAcces("residence.bandeau.regles"), plans = app.elementAcces("residence.bandeau.plans")
        XCTAssertTrue(app.amener(regles))
        XCTAssertTrue(regles.label.hasSuffix("2"), "deux règles, sans déplier : \(regles.label)")
        XCTAssertFalse(app.staticTexts["Tri des déchets"].exists, "pliées à l'arrivée")
        LancementCaptures.capturer("residence-1-fiche-pliee")

        app.deplier(regles)
        XCTAssertTrue(app.staticTexts["Tri des déchets"].apparait())
        LancementCaptures.capturer("residence-2-regles")
        app.deplier(plans)
        XCTAssertTrue(app.staticTexts["Plan du sous-sol"].apparait())
        XCTAssertTrue(app.staticTexts["Tri des déchets"].disparait(), "un seul bandeau ouvert à la fois")
        LancementCaptures.capturer("residence-3-plans")
        app.replier(plans)
        XCTAssertTrue(app.staticTexts["Plan du sous-sol"].disparait())
    }

    /// Une rubrique qui ne s'est pas lue le dit sur son bandeau, sans compte ; les autres gardent le leur.
    @MainActor
    func testUneRubriqueIllisibleLeDitSurSonBandeau() throws {
        let app = LancementCaptures.lancer(arguments: lien("/residence") + ["-rubrique-en-panne", "plans"])
        let plans = app.elementAcces("residence.bandeau.plans")
        XCTAssertTrue(app.amener(plans))
        XCTAssertTrue(plans.label.hasSuffix("Chargement impossible"), "ni 0, ni aucun compte : \(plans.label)")
        LancementCaptures.capturer("residence-4-illisible")
        app.deplier(plans)
        XCTAssertTrue(app.libelleAcces("Réessayer").apparait(), "dépliée, elle se relit")
        XCTAssertTrue(app.elementAcces("residence.bandeau.reglement").label.hasSuffix("1"), "les autres se lisent")
    }

    /// Un lien vers un rapport ouvre la rubrique qui le porte, et l'amène à l'écran : c'est la dernière de la page.
    @MainActor
    func testUnLienOuvreLaRubriqueDuRapport() throws {
        let app = LancementCaptures.lancer(arguments: lien("/residence#diag-5"))
        let rapport = app.libelleAcces("DTG — rapport final")
        XCTAssertTrue(rapport.apparait(), "sa rubrique, dépliée")
        app.immobile(rapport)
        let ecran = app.windows.firstMatch.frame
        XCTAssertTrue(
            ecran.contains(CGPoint(x: rapport.frame.midX, y: rapport.frame.midY)),
            "amené à l'écran : \(rapport.frame) dans \(ecran)")
        LancementCaptures.capturer("residence-5-lien")
    }

    /// « Voir le règlement dans la Fiche » ouvre son bandeau, pas le haut de la Fiche.
    @MainActor
    func testLeReglementSOuvreDansLaFiche() throws {
        let app = LancementCaptures.lancer(arguments: ["-push-touchee", "/residence/reglement"])
        let voir = app.libelleAcces("Voir le règlement")
        XCTAssertTrue(voir.apparait())
        app.toucher(voir, jusqua: app.elementAcces("residence.bandeau.reglement"))
        XCTAssertTrue(
            app.elementAcces("residence.bandeau.reglement").attendre("value BEGINSWITH 'dépli'"), "déplié d'office")
    }

    /// Le Carnet : un bandeau par équipement, son dernier fait et ses visites attendues lisibles sans déplier ;
    /// l'équipement ouvert se retrouve au retour sur l'onglet.
    @MainActor
    func testLeCarnetSePlieParEquipement() throws {
        let app = LancementCaptures.lancer(arguments: ["-push-touchee", "/residence/carnet"])
        let chaufferie = app.elementAcces("carnet.bandeau.chaufferie")
        let ascenseur = app.elementAcces("carnet.bandeau.ascenseur")
        let toiture = app.elementAcces("carnet.bandeau.toiture")
        XCTAssertTrue(toiture.apparait())
        XCTAssertTrue(toiture.label.contains("11\u{00A0}avr.\u{00A0}2026"), "le dernier fait PASSÉ : \(toiture.label)")
        XCTAssertTrue(ascenseur.label.contains("1 visite attendue"), ascenseur.label)
        XCTAssertFalse(app.staticTexts["Révision annuelle de la chaudière"].exists, "pliés à l'arrivée")
        LancementCaptures.capturer("residence-6-carnet-plie")
        app.deplier(chaufferie)
        XCTAssertTrue(app.staticTexts["Révision annuelle de la chaudière"].apparait())
        LancementCaptures.capturer("residence-7-carnet")

        let ongletFiche = app.buttons["Fiche"], ongletCarnet = app.buttons["Carnet d’entretien"]
        guard ongletFiche.exists else { return }
        app.toucher(ongletFiche, jusqua: app.staticTexts["AA0-000-000"])
        app.toucher(ongletCarnet, jusqua: app.staticTexts["Révision annuelle de la chaudière"])
    }
}
