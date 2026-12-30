// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Le voile du haut, pour une barre qui ne montre pas de titre (#885) : iOS 27 ne le pose de
    /// lui-même que sous un titre, et le contenu défilait à nu derrière les boutons. Seulement une
    /// fois la page descendue : au repos, il coupait le haut du grand titre. Rien avant iOS 27, où
    /// le système pose un fondu dans les deux cas. À poser sur l'écran qui montre le défaut, pas partout.
    /// `actif` : une barre qui ne montre son titre que parfois (`FeuilleDeSaisie`, #900), sans changer l'identité de l'écran.
    @ViewBuilder
    func voileEnDefilant(actif: Bool = true) -> some View {
        if #available(iOS 27.0, *) {
            modifier(VoileEnDefilant(actif: actif))
        } else {
            self
        }
    }
}

/// L'état vit ici, pas dans l'écran : il ne change qu'au passage du seuil, et ne recalcule que ce
/// modificateur, jamais la liste.
@available(iOS 27.0, *)
private struct VoileEnDefilant: ViewModifier {
    let actif: Bool
    @State private var descendu = false

    /// Au-delà d'un frémissement du doigt. En haut, et tiré pour actualiser, la page est à zéro ou moins.
    private static let seuil: CGFloat = 8

    func body(content: Content) -> some View {
        content
            .scrollEdgeEffectStyle(actif && descendu ? .hard : nil, for: .top)
            .onScrollGeometryChange(for: Bool.self) { geometrie in
                geometrie.contentOffset.y + geometrie.contentInsets.top > Self.seuil
            } action: { _, passe in
                descendu = passe
            }
    }
}
