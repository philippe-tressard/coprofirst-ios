// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « À propos » : les pages légales dans la langue de l'interface (#854).
final class AProposUITests: XCTestCase {
    /// En français, le texte qui fait foi se lit seul : ni avis ni lien.
    @MainActor
    func testEnFrancaisLaPageSeLitSansAvis() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("À propos", jusqua: app.elementAcces("a-propos.mention"))
        app.toucher(app.elementAcces("a-propos.mentions"), jusqua: app.elementAcces("a-propos.texte-legal"))
        XCTAssertTrue(app.libelleAcces("Éditeur").exists, "le texte de la résidence")
        XCTAssertFalse(app.elementAcces("a-propos.avis-langue").exists)
        XCTAssertFalse(app.elementAcces("a-propos.version-qui-fait-foi").exists)
    }

    /// En anglais : une traduction publiée se lit sous l'avis servi, dont le lien montre ici la
    /// version qui fait foi ; un texte non traduit reste en français, sous l'avis et sans lien.
    @MainActor
    func testLesPagesLegalesSuiventLaLangue() throws {
        let app = LancementCaptures.lancer(arguments: ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"])
        let tablette = UIDevice.current.userInterfaceIdiom == .pad
        if !tablette {
            app.toucher(app.descendants(matching: .any)["More"].firstMatch, jusqua: app.navigationBars["More"])
        }
        let entree = app.elementAcces(tablette ? "barre.a-propos" : "plus.a-propos")
        app.toucher(entree, jusqua: app.elementAcces("a-propos.mention"))

        let avis = app.elementAcces("a-propos.avis-langue")
        let lien = app.elementAcces("a-propos.version-qui-fait-foi")
        app.toucher(app.elementAcces("a-propos.confidentialite"), jusqua: avis)
        XCTAssertTrue(avis.label.hasPrefix("Courtesy translation"), "l'avis servi")
        XCTAssertTrue(app.libelleAcces("Data controller").exists, "le texte traduit")
        LancementCaptures.capturer("a-propos-confidentialite-en")
        app.toucher(lien)
        XCTAssertTrue(app.libelleAcces("Responsable de traitement").apparait(), "la version qui fait foi")
        XCTAssertTrue(avis.disparait() && !lien.exists, "le français fait foi : plus d'avis")

        let mentions = app.elementAcces("a-propos.mentions")
        app.toucher(app.navigationBars["Privacy"].buttons.firstMatch, jusqua: mentions)
        app.toucher(mentions, jusqua: avis)
        XCTAssertTrue(avis.label.hasPrefix("This text is not yet available"), "resté en français")
        XCTAssertTrue(app.libelleAcces("Éditeur").exists && !lien.exists)
        LancementCaptures.capturer("a-propos-mentions-en")
    }
}
