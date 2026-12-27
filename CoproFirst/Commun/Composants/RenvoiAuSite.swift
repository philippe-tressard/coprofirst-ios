// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'un écran laisse au site : une phrase, et le lien vers la page du site qui le porte en entier.
struct RenvoiAuSite: View {
    let texte: String
    /// La route générée de la page visée ; sans elle, la phrase seule.
    let route: String?
    let identifiant: String
    let adresse: URL
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(texte, systemImage: "safari")
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            if let route, let lien = OngletSurLeSite.lien(route, sur: adresse) {
                Link(destination: lien) {
                    Label(TextesAdmin.surLeSite, systemImage: "arrow.up.forward.square")
                        .font(.footnote.weight(.semibold))
                }
                .tint(palette.primary)
                .accessibilityIdentifier(identifiant)
            }
        }
        .padding(.top, 8)
    }
}
