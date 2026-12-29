// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Un formulaire ou une liste sur le fond de la page, écrit une fois (#883) : le gris du système
    /// retiré, celui de la charte à la place.
    ///
    /// SOUS le clavier aussi : `.background(palette.bg)` s'arrête à son bord, et le clavier arrondi
    /// d'iOS 26 découvrait dans ses deux coins le blanc du système (son gris au sombre).
    func fondDeFormulaire() -> some View {
        modifier(FondDeFormulaire())
    }
}

private struct FondDeFormulaire: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { palette.bg.ignoresSafeArea() }
    }
}
