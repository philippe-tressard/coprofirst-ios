// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'en-tête d'une carte qui se déplie : son titre, le chevron qui se retourne, et l'état dit
/// par `.depliage(…)` — « déplié » ou « replié » en valeur, le prochain geste en indication
/// (#384). Écrit une fois pour la fiche d'un prestataire et la carte d'un contrat : recopiée,
/// la seconde avait perdu l'état que VoiceOver dit et que `deplier(_:)` lit (#601).
struct EnTeteDepliable: View {
    /// Ce que la copropriété a saisi (un nom, un libellé) : affiché tel quel.
    let titre: String
    @Binding var deplie: Bool
    let deplier: String
    let replier: String
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            deplie.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: titre)
                    .font(.headline)
                    .foregroundStyle(palette.text)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textMuted)
                    .rotationEffect(.degrees(deplie ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .depliage(ouvert: deplie, deplier: deplier, replier: replier)
    }
}
