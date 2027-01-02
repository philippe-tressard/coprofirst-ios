// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Ma résidence et l'Annuaire (#12), sur l'API simulée (un compte du conseil syndical).
final class ResidenceUITests: XCTestCase {
    @MainActor
    func testLesTroisOngletsDeLaResidence() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"]
        app.launch()

        // La Fiche s'ouvre d'abord : jusqu'à elle, un toucher perdu de la barre du bas se reprend (#478).
        app.toucher(app.tabBars.buttons["Résidence"], jusqua: app.staticTexts["AA0-000-000"])

        // Trouvés par leur libellé : nommés `onglet…`, lus comme des onglets (#334).
        let ongletCarnet = app.buttons["Carnet d’entretien"]
        let toiture = app.elementAcces("carnet.bandeau.toiture")
        app.toucher(ongletCarnet, jusqua: toiture)
        app.deplier(toiture)
        // Un contrat pas encore commencé : « À venir » dans la gouttière, dit avec sa date (#259).
        let aVenir = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label ENDSWITH %@", ", À venir")).firstMatch
        XCTAssertTrue(aVenir.apparait(), "la gouttière du contrat à venir")

        let ongletReglement = app.buttons["Règlement"]
        app.toucher(ongletReglement, jusqua: app.staticTexts["Puis-je installer une climatisation sur mon balcon ?"])
        XCTAssertFalse(app.buttons["reglement.poser"].isEnabled, "question vide : rien à poser")
        // La phrase servie sous le champ (#830), jamais écrite par l'app.
        let servie = app.descendants(matching: .any).matching(identifier: "reglement.question.avertissement").firstMatch
        XCTAssertTrue(app.amener(servie), "la phrase servie sous le champ")
        XCTAssertTrue(servie.label.contains("telle quelle"), servie.label)
    }

    @MainActor
    func testLeSyndicDeLaFicheOuvreLAnnuaire() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"]
        app.launch()

        app.tabBars.buttons["Résidence"].tap()
        let syndic = app.descendants(matching: .any).matching(identifier: "residence.syndic").firstMatch
        XCTAssertTrue(syndic.apparait())
        syndic.tap()
        XCTAssertTrue(app.staticTexts["Gestionnaire de copropriété"].apparait())
        // Par l'identifiant, pas par le type : un `Link` est un lien sous iOS 27, pas sous iOS 26.
        let appeler = app.descendants(matching: .any).matching(identifier: "annuaire.appeler")
            .matching(NSPredicate(format: "label CONTAINS '01 99 00 00 01'")).firstMatch
        XCTAssertTrue(appeler.apparait())
    }

    /// Une fiche jamais saisie (le 404 de `GET /copropriete`) : l'état vide du site, sans
    /// erreur ni « Réessayer » (#645).
    @MainActor
    func testUneFicheJamaisSaisieDitResidenceNonConfiguree() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil", "-fiche-absente"]
        app.launch()

        app.toucher(app.tabBars.buttons["Résidence"], jusqua: app.staticTexts["Résidence non configurée"])
        XCTAssertTrue(app.staticTexts["Les informations de la résidence ne sont pas encore disponibles."].apparait())
        XCTAssertFalse(app.buttons["Réessayer"].exists, "une fiche absente n'est pas une erreur à réessayer")
    }
}
