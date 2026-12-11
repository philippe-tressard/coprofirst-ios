// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// L'app en anglais (#540). Les tests d'interface jouent en français, forcé par le schéma
/// (`language: fr`, project-schemas.yml) ; ceux-ci seuls lancent l'app autrement, et le disent.
final class LangueUITests: XCTestCase {
    /// Un iPhone réglé en anglais (`-AppleLanguages`, l'argument que le schéma pose pour le
    /// français) : l'app se lit en anglais d'elle-même, sans rien choisir au Profil. Rouge tant
    /// que le catalogue n'est pas embarqué — l'app ne parlait que français.
    @MainActor
    func testUnIPhoneEnAnglaisLitLAppEnAnglais() throws {
        let app = LancementCaptures.lancer(arguments: ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"])
        XCTAssertTrue(app.descendants(matching: .any)["More"].firstMatch.apparait(), "« Plus », en anglais")
        XCTAssertFalse(app.descendants(matching: .any)["Plus"].firstMatch.exists)
    }

    /// Profil › Langue : un segment par langue embarquée, lu sans son drapeau (décoratif,
    /// décision du 10/12/2026) ; l'anglais choisi s'applique sans relancer, le français revient.
    @MainActor
    func testLeProfilChangeDeLangueSansRelancer() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        XCTAssertTrue(app.navigationBars["Profil"].apparait(), "le français, forcé par le schéma")
        let choix = app.segmentedControls["profil.langue"]
        XCTAssertTrue(app.amener(choix), "deux langues embarquées : la section Langue paraît")
        let francais = choix.buttons["Français"]
        let anglais = choix.buttons["English"]
        XCTAssertTrue(francais.exists && anglais.exists, "les segments se lisent sans le drapeau")
        XCTAssertTrue(francais.isSelected)

        app.toucher(anglais)
        XCTAssertTrue(app.navigationBars["Profile"].apparait(), "l'anglais s'applique sans relancer")
        // La langue s'applique en reconstruisant l'app depuis sa racine (`langueAppliquee`) : la
        // page reprend en haut, la section revient sous le pli.
        XCTAssertTrue(app.amener(choix), "la section Langue, en anglais")
        app.toucher(choix.buttons["Français"])
        XCTAssertTrue(app.navigationBars["Profil"].apparait(), "le français revient")
    }
}
