// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une ligne à cocher d'une feuille : le rond, puis ce que l'appelant y dit — les lots d'un arrivant
/// (#723), les badges d'un bail (#754). `coche: nil` : la ligne se lit, sans se cocher.
struct LigneACocher<Contenu: View>: View {
    let coche: Bool?
    let identifiant: String
    let basculer: () -> Void
    @ViewBuilder let contenu: () -> Contenu
    @Environment(\.palette) private var palette

    var body: some View {
        if let coche {
            Button(action: basculer) {
                HStack(spacing: 10) {
                    Image(systemName: coche ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(coche ? palette.primary : palette.textMuted)
                        .accessibilityHidden(true)
                    contenu()
                    Spacer(minLength: 0)
                }
                .frame(minHeight: Mise.cible)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(coche ? .isSelected : [])
            .accessibilityIdentifier(identifiant)
        } else {
            contenu()
                .frame(minHeight: Mise.cible)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(identifiant)
        }
    }
}
