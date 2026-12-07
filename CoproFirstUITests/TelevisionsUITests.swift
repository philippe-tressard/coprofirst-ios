// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Profil › Mes TV (#443) : un LOCATAIRE appaire sa TV avec le code qu'elle affiche, la voit dans
/// la liste, la retire — sans passer par l'Espace CS. Une installation dont le contrat ne se lit
/// pas n'offre pas l'entrée (au plancher depuis #473). Sur l'API simulée : seul `BCDF-GHJK` est
/// un code en attente.
final class TelevisionsUITests: XCTestCase {
    /// Un locataire, sur l'installation simulée, qui sert le plancher : la TV du compte y est
    /// servie (#473) — aucune version figée ici, elle tomberait sous le plancher à sa montée (#464).
    private let porte = ["-compte", "locataire"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func ouvrirMesTV(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirLeProfil()
        return app
    }

    @MainActor
    func testUnLocataireAppaireVoitEtRetireSaTV() throws {
        let app = ouvrirMesTV(porte)
        let entree = app.elementAcces("profil.televisions")
        XCTAssertTrue(app.amener(entree, essais: 40), "Mes appareils › Mes TV, à tout profil")
        let appairer = app.elementAcces("televisions.appairer")
        app.toucher(entree, jusqua: appairer)
        XCTAssertTrue(app.elementAcces("television.3").apparait(), "les TV du compte")
        LancementCaptures.capturer("televisions-1-liste")

        // Un code inconnu : la phrase du serveur, dans la feuille.
        let code = app.elementAcces("televisions.feuille.code")
        app.toucher(appairer, jusqua: code)
        app.toucher(code)
        code.typeText("zzzz-zzzz")
        let nom = app.elementAcces("televisions.feuille.nom")
        app.toucher(nom)
        nom.typeText("Bureau")
        let enregistrer = app.elementAcces("televisions.feuille.enregistrer")
        app.toucher(enregistrer)
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Code inconnu ou expiré")).firstMatch
                .apparait(),
            "la phrase du serveur")

        // Le code affiché par la TV : la feuille se ferme, la TV entre dans la liste à la relecture.
        app.toucher(code)
        code.typeText(XCUIKeyboardKey.delete.rawValue.repeating(9) + "bcdfghjk")
        LancementCaptures.capturer("televisions-2-appairer")
        app.toucher(enregistrer)
        XCTAssertTrue(code.disparait(), "la feuille se ferme sur l'appairage")
        XCTAssertTrue(app.elementAcces("television.8").apparait(), "la TV appairée, relue")

        // Le retrait, confirmé en rouge.
        app.toucher(app.elementAcces("television.8.retirer"))
        let confirmer = app.elementAcces("televisions.retirer.confirmer")
        XCTAssertTrue(confirmer.apparait(), "le retrait se confirme")
        app.toucher(confirmer)
        XCTAssertTrue(app.elementAcces("television.8").disparait(), "elle quitte la liste")
    }

    /// Une installation dont le contrat ne se lit pas n'offre pas Mes TV : défaut fermé
    /// (`sert(.plancher)`, #473).
    @MainActor
    func testSansContratLisibleLEntreeNeSOffrePas() throws {
        let app = ouvrirMesTV(["-compte", "locataire", "-contrat", "2.x"])
        // L'entrée la plus basse du compte, sous les autres : le compte est lu, la liste posée.
        let suppression = app.elementAcces("profil.suppression.demander")
        XCTAssertTrue(app.amener(suppression, essais: 40), "le Profil, lu jusqu'en bas")
        XCTAssertFalse(app.elementAcces("profil.televisions").sonde(), "aucun appairage sans contrat lisible")
    }
}

private extension String {
    func repeating(_ fois: Int) -> String { String(repeating: self, count: fois) }
}
