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

    /// Profil › Langue (#546) : Automatique, 🇫🇷 Français, 🇬🇧 English, les drapeaux lus sans
    /// leur signe (décoratif, décision du 10/12/2026). Un compte qui n'a rien choisi a
    /// « Automatique » coché, et la note dit la langue de l'appareil ; l'anglais choisi s'applique
    /// sans relancer, puis « Automatique » rend l'appareil — le français, forcé par le schéma.
    @MainActor
    func testLeProfilChangeDeLangueSansRelancer() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        XCTAssertTrue(app.navigationBars["Profil"].apparait(), "le français, forcé par le schéma")
        // Les segments se cherchent DANS la section : le thème a aussi son « Automatique ».
        let choix = app.segmentedControls["profil.langue"]
        XCTAssertTrue(app.amener(choix), "deux langues embarquées : la section Langue paraît")
        XCTAssertTrue(choix.buttons["Automatique"].isSelected, "rien choisi : « Automatique » coché")
        XCTAssertTrue(choix.buttons["Français"].exists, "lu sans le drapeau")
        XCTAssertTrue(app.libelleAcces("« Automatique » suit la langue de votre appareil").exists, "la note")

        app.toucher(choix.buttons["English"])
        XCTAssertTrue(app.navigationBars["Profile"].apparait(), "l'anglais s'applique sans relancer")
        // (#854) Le texte des droits, en anglais, sous l'avis que le français fait foi.
        let avis = app.elementAcces("profil.droits.avis")
        XCTAssertTrue(app.amener(avis, essais: 20), "l'avis de traduction")
        XCTAssertTrue(app.elementAcces("profil.droits").label.hasPrefix("Under the GDPR"))
        LancementCaptures.capturer("profil-droits-en")
        // La langue s'applique en reconstruisant l'app depuis sa racine (`langueAppliquee`) : la
        // page reprend en haut, la section revient sous le pli.
        XCTAssertTrue(app.amener(choix), "la section Langue, en anglais")
        let auto = choix.buttons["Automatic"]
        XCTAssertTrue(choix.buttons["English"].isSelected && auto.exists)
        XCTAssertFalse(app.libelleAcces("“Automatic” follows").exists, "pas de note : l'anglais est choisi")
        app.toucher(auto)
        XCTAssertTrue(app.navigationBars["Profil"].apparait(), "« Automatique » rend l'appareil : le français")
    }
}
