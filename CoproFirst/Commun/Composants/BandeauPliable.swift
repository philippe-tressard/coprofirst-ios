// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un bandeau d'un écran long (`SectionRepliee.svelte` en série) : son titre, son compte, et son contenu
/// quand il est ouvert. L'écran tient l'accordéon (`Depli`) — un seul ouvert à la fois — et le défilement.
/// Écrit une fois pour « Matériel & clés » (#927), la Fiche et le Carnet d'entretien (#936).
struct BandeauPliable<Signal: View, Contenu: View>: View {
    let titre: String
    /// `nil` : on n'a pas pu lire. « 0 » dirait qu'il n'y a rien.
    let compte: Int?
    let pli: Pliage
    /// Ce qui demande d'agir, lisible sans déplier.
    @ViewBuilder let signal: () -> Signal
    @ViewBuilder let contenu: () -> Contenu
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            EnTetePliee(titre: titre, police: .headline, pli: pli) {
                signal()
                if let compte {
                    Text(FormatsDuSite.nombre(compte))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(palette.textMuted)
                }
            }
            .accessibilityAddTraits(.isHeader)
            if pli.ouvert { contenu().transition(.opacity) }
        }
    }
}

extension BandeauPliable where Signal == EmptyView {
    init(titre: String, compte: Int?, pli: Pliage, @ViewBuilder contenu: @escaping () -> Contenu) {
        self.init(titre: titre, compte: compte, pli: pli, signal: { EmptyView() }, contenu: contenu)
    }
}
