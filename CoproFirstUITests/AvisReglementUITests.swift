// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// #71 — l'avis du règlement à renvois (contrat 1.14.0), sur l'API simulée : « Ce qui
/// fonde l'avis » se lit d'emblée, et un fondement ouvre sa section et amène à son
/// extrait. `TEST_RUNNER_CAPTURES`, `TEST_RUNNER_THEME` et `TEST_RUNNER_GRAND_TEXTE`
/// en laissent les captures (`LancementCaptures`).
final class AvisReglementUITests: XCTestCase {
    @MainActor
    func testUnFondementOuvreSaSectionEtAmeneASonExtrait() throws {
        let app = LancementCaptures.lancer()
        ouvrirLAvis(app, question: "Puis-je installer une climatisation sur mon balcon ?")

        let fondement = element(app, "avis.fondement.AG1")
        XCTAssertTrue(fondement.apparait(), "les fondements se lisent sans rien déplier")
        XCTAssertFalse(element(app, "avis.extrait.AG1").exists, "les sections sont pliées d'abord")
        LancementCaptures.capturer("avis-renvois")

        fondement.tap()
        let extrait = element(app, "avis.extrait.AG1")
        XCTAssertTrue(extrait.apparait(), "le fondement ouvre la section des AG")
        XCTAssertTrue(extrait.isHittable, "et fait venir l'extrait à l'écran")
        XCTAssertFalse(element(app, "avis.extrait.R1").exists, "une seule section ouverte à la fois")
        LancementCaptures.capturer("avis-renvois-extrait")

        element(app, "avis.section.assemblees").tap()
        XCTAssertTrue(element(app, "avis.extrait.AG1").disparait(), "le bandeau replie sa section")
    }

    @MainActor
    func testUnAvisDAvantSeLitSectionApresSection() throws {
        let app = LancementCaptures.lancer()
        ouvrirLAvis(app, question: "Puis-je poser une jardinière sur le garde-corps ?")
        XCTAssertTrue(app.descendants(matching: .any)["Extraits du règlement"].apparait())
        XCTAssertFalse(element(app, "avis.fondements").exists, "sans renvois, pas de fondements")
        LancementCaptures.capturer("avis-avant")
    }

    /// #536 — toujours en très grand texte (AX5) : l'avertissement y tient un écran, le champ de
    /// la question et les cartes viennent deux et trois écrans plus bas, et le `LazyVStack` ne les
    /// crée qu'en approchant. Un utilisateur les atteint en faisant défiler : le test aussi.
    @MainActor
    func testEnTresGrandTexteLaQuestionEtLAvisSAtteignentEnDefilant() throws {
        let app = LancementCaptures.lancer(taille: .ax5)
        ouvrirLAvis(app, question: "Puis-je poser une jardinière sur le garde-corps ?")
    }

    @MainActor
    private func ouvrirLAvis(_ app: XCUIApplication, question: String) {
        let barre = app.tabBars.firstMatch
        XCTAssertTrue(barre.apparait())
        // Les onglets d'abord, au plafond commun : sur un runner lent, l'écran n'était pas
        // encore là quand la sonde cherchait « Règlement », et le test prenait la voie des
        // grandes tailles (CI de #251, 16/11/2026, #258). Jusqu'à eux : un toucher perdu de la
        // barre du bas se reprend (#478).
        let onglets = element(app, "residence.onglets")
        app.toucher(barre.descendants(matching: .any)["Résidence"].firstMatch, jusqua: onglets)
        let onglet = app.descendants(matching: .any)["Règlement"].firstMatch
        if !onglet.sonde() {
            // Aux tailles d'accessibilité, les onglets sont un menu (`ResidenceView.choixOnglet`).
            // Nu, et déclaré (scripts/touchers_onglets.py) : une reprise refermerait le menu (#334).
            app.toucher(onglets)
        }
        XCTAssertTrue(onglet.apparait())
        // L'avertissement, en tête de la page à toute taille. Le champ de la question le suit, puis
        // la carte : le `LazyVStack` ne les crée qu'en approchant (#334), et en très grand texte ils
        // sont deux et trois écrans plus bas — le champ attendu là manquait à coup sûr (#536).
        app.toucher(onglet, jusqua: element(app, "reglement.avertissement"))
        XCTAssertTrue(app.amener(element(app, "reglement.question")), "le champ de la question s'atteint (#536)")
        let carte = app.descendants(matching: .any)[question].firstMatch
        // 20 petits défilements au plus : en AX5, le champ puis la carte en ont pris 12 (iOS 26.5, 09/12/2026).
        XCTAssertTrue(app.amener(carte, essais: 20), "la carte de la question s'atteint")
        // Jusqu'à la page de l'avis (#532) : nu, un toucher perdu sous charge laissait la liste, et
        // l'avis manquait 30 s plus loin (PR #529, run 48108099807). Une reprise retrouverait la
        // question dans le TITRE de la page, si elle tarde : un texte, qu'un toucher n'ouvre pas.
        app.toucher(carte, jusqua: app.navigationBars["Avis sur le règlement"])
    }

    private func element(_ app: XCUIApplication, _ identifiant: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifiant).firstMatch
    }
}
