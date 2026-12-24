// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// La bulle de l'avis au très grand texte (#784) : une phrase sur plusieurs lignes reste dans la bulle ;
// sur une ligne, la bulle reste une capsule.

private let tailles: [UIContentSizeCategory] = [
    .extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
    .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge,
    .accessibilityExtraExtraExtraLarge,
]

@MainActor private func ligne(_ taille: UIContentSizeCategory) -> CGFloat {
    UIFontMetrics(forTextStyle: .subheadline).scaledValue(
        for: AvisEphemere.ligne, compatibleWith: UITraitCollection(preferredContentSizeCategory: taille))
}

@MainActor
@Test(arguments: tailles)
func unAvisLongResteDansSaBulle(taille: UIContentSizeCategory) {
    let cadre = CGRect(x: 0, y: 0, width: 358, height: 500)
    let bulle = AvisEphemere.forme(ligne: ligne(taille)).path(in: cadre)
    let contenu = cadre.insetBy(dx: AvisEphemere.margeHorizontale, dy: AvisEphemere.margeVerticale)

    for coin in [
        CGPoint(x: contenu.minX, y: contenu.minY), CGPoint(x: contenu.maxX, y: contenu.minY),
        CGPoint(x: contenu.minX, y: contenu.maxY), CGPoint(x: contenu.maxX, y: contenu.maxY),
    ] {
        #expect(bulle.contains(coin), "\(coin) sort de la bulle")
    }
}

@MainActor
@Test(arguments: tailles)
func unAvisDUneLigneResteUneCapsule(taille: UIContentSizeCategory) {
    let police = UIFont.preferredFont(
        forTextStyle: .subheadline, compatibleWith: UITraitCollection(preferredContentSizeCategory: taille))
    let hauteur = police.lineHeight + 2 * AvisEphemere.margeVerticale

    let borne = AvisEphemere.forme(ligne: ligne(taille)).borne

    #expect(FormeDePastille.rayon(hauteur: hauteur, borne: borne) == hauteur / 2)
}
