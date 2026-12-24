// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// L'avis éphémère dit le résultat par sa couleur, comme l'avis du site (#773), et se lit dans les deux thèmes,
// sous chaque palette (#772). Le contraste est celui de WCAG, sur les teintes que la vue emploie.

@MainActor @Suite struct ContrasteDeLAvisTests {
    private struct Composantes { var rouge: CGFloat = 0, vert: CGFloat = 0, bleu: CGFloat = 0, alpha: CGFloat = 1 }

    private static func composantes(_ couleur: Color, _ theme: UIUserInterfaceStyle) -> Composantes {
        var lue = Composantes()
        UIColor(couleur).resolvedColor(with: UITraitCollection(userInterfaceStyle: theme))
            .getRed(&lue.rouge, green: &lue.vert, blue: &lue.bleu, alpha: &lue.alpha)
        return lue
    }

    private static func luminance(_ couleur: Composantes) -> CGFloat {
        func lineaire(_ valeur: CGFloat) -> CGFloat {
            valeur <= 0.03928 ? valeur / 12.92 : pow((valeur + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lineaire(couleur.rouge) + 0.7152 * lineaire(couleur.vert) + 0.0722 * lineaire(couleur.bleu)
    }

    private static func contraste(_ une: Composantes, _ autre: Composantes) -> CGFloat {
        let (basse, haute) = (min(luminance(une), luminance(autre)), max(luminance(une), luminance(autre)))
        return (haute + 0.05) / (basse + 0.05)
    }

    @Test func laMesureEstCelleDeWCAG() {
        let noir = Composantes(), blanc = Composantes(rouge: 1, vert: 1, bleu: 1)
        #expect(abs(Self.contraste(noir, blanc) - 21) < 0.001)
        #expect(abs(Self.contraste(blanc, blanc) - 1) < 0.001)
    }

    @Test(arguments: Palette.parCode.keys.sorted(), [UIUserInterfaceStyle.light, .dark])
    func chaqueTonSeLitDansLesDeuxThemes(_ code: String, _ theme: UIUserInterfaceStyle) throws {
        let palette = try #require(Palette.parCode[code])
        for ton in TonAvis.allCases {
            let teintes = AvisEphemere.teintes(ton, palette)
            let fond = Self.composantes(teintes.fond, theme)
            let mesure = Self.contraste(Self.composantes(teintes.texte, theme), fond)
            let ou = "\(code), \(theme == .dark ? "sombre" : "clair"), \(ton.rawValue)"
            #expect(mesure >= 4.5, "\(ou) : \(mesure)")
            #expect(fond.alpha == 1, "\(ou) : la page transparaîtrait")
        }
    }

    /// La table du site (`.toast-…` de `Toast.svelte`) : le texte, le fond et le filet de chaque état.
    @Test(arguments: Palette.parCode.keys.sorted())
    func laCouleurDitLeResultat(_ code: String) throws {
        let palette = try #require(Palette.parCode[code])
        let attendues: [TonAvis: [Color]] = [
            .success: [palette.successTexte, palette.successFond, palette.success],
            .error: [palette.danger, palette.dangerFond, palette.danger],
            .warning: [palette.warningTexte, palette.warningFond, palette.warning],
            .info: [palette.primaryDark, palette.primaryLight, palette.primary],
        ]
        for ton in TonAvis.allCases {
            let teintes = AvisEphemere.teintes(ton, palette)
            #expect([teintes.texte, teintes.fond, teintes.filet] == attendues[ton], "\(ton.rawValue)")
        }
    }
}
