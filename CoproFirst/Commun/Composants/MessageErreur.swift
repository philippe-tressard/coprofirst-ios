// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une erreur dite en une phrase, avec, au besoin, de quoi réessayer.
struct MessageErreur: View {
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille
    let texte: String
    var reessayer: (() -> Void)?

    var body: some View {
        // Aux tailles d'accessibilité, « Réessayer » passe sous la phrase : à côté, chaque mot se coupait (#898).
        let empile = reessayer != nil && taille.isAccessibilitySize
        let disposition =
            empile
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(palette.danger)
                .accessibilityHidden(true)
            disposition {
                Text(texte)
                    .font(.subheadline)
                    .foregroundStyle(palette.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: empile)
                if let reessayer {
                    Button("Réessayer", action: reessayer)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.primary)
                        .frame(minHeight: Mise.cible)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(palette.dangerFond, in: .rect(cornerRadius: Mise.rayon, style: .continuous))
        .accessibilityElement(children: .combine)
        .transition(.opacity)
    }
}
