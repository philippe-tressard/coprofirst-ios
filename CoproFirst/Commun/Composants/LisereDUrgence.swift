// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Le fond d'une carte et, si elle presse, le liseré rouge à son bord gauche : le contenu
    /// s'en écarte d'autant. Écrit une fois pour la carte du Fil et celle de Dossiers, qui ne
    /// peuvent pas diverger ; QUAND il paraît reste à chacune.
    func lisereDUrgence(_ presse: Bool, fond: some View) -> some View {
        modifier(LisereDUrgence(presse: presse, fond: fond))
    }
}

private struct LisereDUrgence<Fond: View>: ViewModifier {
    let presse: Bool
    let fond: Fond
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .padding(.leading, presse ? Mise.lisereUrgent : 0)
            .background { fond }
            .overlay(alignment: .leading) {
                if presse { palette.danger.frame(width: Mise.lisereUrgent) }
            }
    }
}
