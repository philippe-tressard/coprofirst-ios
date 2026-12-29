// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Le fond de la charte sous une page ou une feuille, écrit une fois (#883).
    ///
    /// SOUS le clavier aussi : `.background(palette.bg)` s'arrête à son bord, et le clavier arrondi
    /// d'iOS 26 découvrait dans ses deux coins le blanc du système (son gris au sombre). Ailleurs,
    /// les deux s'étendent autant. Pas pour une barre ni un petit élément : il en déborderait.
    func fondDePage() -> some View {
        modifier(FondDePage())
    }

    /// Un formulaire ou une liste sur le fond de la page : le gris du système retiré, celui de la
    /// charte à la place.
    func fondDeFormulaire() -> some View {
        scrollContentBackground(.hidden).fondDePage()
    }
}

private struct FondDePage: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content.background { palette.bg.ignoresSafeArea() }
    }
}
