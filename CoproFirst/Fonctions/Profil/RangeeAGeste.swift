// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une rangée du Profil qui porte un geste : l'identité à gauche, le bouton à droite — en
/// colonne au très grand texte, quand la ligne ne tient plus. Écrite une fois pour les
/// personnes masquées et les télévisions du compte (#605).
struct RangeeAGeste<Identite: View, Bouton: View>: View {
    /// L'identifiant de la rangée, que les tests d'interface lisent (`masque.<id>`, `television.<id>`).
    let identifiant: String
    @ViewBuilder let identite: () -> Identite
    @ViewBuilder let bouton: () -> Bouton
    @Environment(\.palette) private var palette

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { identite(); Spacer(minLength: 8); bouton() }
            VStack(alignment: .leading, spacing: 8) { identite(); bouton() }
        }
        .padding(.vertical, 4)
        .listRowBackground(palette.surface)
        // Un conteneur : l'identifiant de la rangée ne recouvre pas celui de son bouton.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifiant)
    }
}
