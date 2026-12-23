// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// L'avis éphémère se lit dans les deux thèmes, sous chaque palette (#772) : son texte clair sur un fond devenu
// clair en sombre tombait à 1,1:1. Le contraste est celui de WCAG, sur les teintes que la vue emploie.

@Suite struct ContrasteDeLAvisTests {
    private struct Composantes { var rouge: CGFloat = 0, vert: CGFloat = 0, bleu: CGFloat = 0, alpha: CGFloat = 1 }

    private static func composantes(_ couleur: Color, _ theme: UIUserInterfaceStyle) -> Composantes {
        var lue = Composantes()
        UIColor(couleur).resolvedColor(with: UITraitCollection(userInterfaceStyle: theme))
            .getRed(&lue.rouge, green: &lue.vert, blue: &lue.bleu, alpha: &lue.alpha)
        return lue
    }

    /// `dessus` posée sur un gris opaque : le fond de l'avis laisse voir l'écran à travers lui.
    private static func posee(_ dessus: Composantes, sur gris: CGFloat) -> Composantes {
        func melange(_ valeur: CGFloat) -> CGFloat { valeur * dessus.alpha + gris * (1 - dessus.alpha) }
        return Composantes(rouge: melange(dessus.rouge), vert: melange(dessus.vert), bleu: melange(dessus.bleu))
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
    func lAvisSeLitDansLesDeuxThemes(_ code: String, _ theme: UIUserInterfaceStyle) throws {
        let teintes = AvisEphemere.teintes(try #require(Palette.parCode[code]))
        let texte = Self.composantes(teintes.texte, theme), fond = Self.composantes(teintes.fond, theme)
        for gris in [CGFloat(0), 1] {
            let mesure = Self.contraste(texte, Self.posee(fond, sur: gris))
            #expect(mesure >= 4.5, "\(code), \(theme == .dark ? "sombre" : "clair"), sur \(gris) : \(mesure)")
        }
    }
}
