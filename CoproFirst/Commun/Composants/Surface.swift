// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// La surface de la charte : le fond `surface` au rayon des cartes, et son filet — écrits une
    /// fois pour la carte, les champs, la recherche, les contacts (#605). Seule la teinte du filet
    /// change d'une vue à l'autre (`border`, `borderChamp`, l'erreur, le focus, l'accent) ;
    /// `contour: nil`, le fond seul.
    func surface(contour: Color?, epaisseur: CGFloat = 1, rayon: CGFloat = Mise.rayon) -> some View {
        modifier(SurfaceCharte(contour: contour, epaisseur: epaisseur, rayon: rayon))
    }
}

private struct SurfaceCharte: ViewModifier {
    let contour: Color?
    let epaisseur: CGFloat
    let rayon: CGFloat
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .background(palette.surface, in: .rect(cornerRadius: rayon, style: .continuous))
            .overlay {
                if let contour {
                    RoundedRectangle(cornerRadius: rayon, style: .continuous)
                        .strokeBorder(contour, lineWidth: epaisseur)
                }
            }
    }
}
