// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une date facultative d'un formulaire, que l'interrupteur dit connue ou non : l'entrée d'un bail (#756), l'achat
/// ou le début du bail déclaré (#837).
struct ChampDateFacultative: View {
    let libelle: String
    @Binding var connue: Bool
    @Binding var date: Date
    let identifiant: String

    var body: some View {
        Toggle(isOn: $connue.animation(.snappy)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(libelle)
                if !connue { Text(TextesAcces.nonRenseignee).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .accessibilityIdentifier(identifiant)
        if connue {
            DatePicker(libelle, selection: $date, displayedComponents: .date)
                .accessibilityIdentifier("\(identifiant).date")
        }
    }
}
