// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'en-tête d'une carte qui se déplie : son titre, le chevron qui se retourne, et l'état dit
/// par `.depliage(…)` — « déplié » ou « replié » en valeur, le prochain geste en indication
/// (#384). Écrit une fois pour la fiche d'un prestataire, la carte d'un contrat et la liste des
/// baux (#906) : recopiée, la seconde avait perdu l'état que VoiceOver dit et que
/// `deplier(_:)` lit (#601).
struct EnTeteDepliable<Etat: View>: View {
    /// Ce que la copropriété a saisi (un nom, un libellé) : affiché tel quel.
    let titre: String
    /// Sous le titre, lisible replié comme déplié.
    var precision: String?
    var police: Font
    /// La cible d'un en-tête d'une seule ligne.
    var hauteurMinimale: CGFloat = 0
    @Binding var deplie: Bool
    let deplier: String
    let replier: String
    /// Une pastille avant le chevron ; au très grand texte, elle passe sous le titre.
    @ViewBuilder let etat: () -> Etat
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        Button {
            deplie.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: titre)
                        .font(police)
                        .foregroundStyle(palette.text)
                        .multilineTextAlignment(.leading)
                    if let precision {
                        Text(verbatim: precision)
                            .font(.subheadline)
                            .foregroundStyle(palette.textMuted)
                            .multilineTextAlignment(.leading)
                    }
                    if taille.isAccessibilitySize { etat() }
                }
                Spacer(minLength: 8)
                if !taille.isAccessibilitySize { etat() }
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textMuted)
                    .rotationEffect(.degrees(deplie ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: hauteurMinimale)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .depliage(ouvert: deplie, deplier: deplier, replier: replier)
    }
}

extension EnTeteDepliable where Etat == EmptyView {
    init(titre: String, deplie: Binding<Bool>, deplier: String, replier: String) {
        self.init(
            titre: titre, precision: nil, police: .headline, deplie: deplie, deplier: deplier, replier: replier
        ) { EmptyView() }
    }
}
