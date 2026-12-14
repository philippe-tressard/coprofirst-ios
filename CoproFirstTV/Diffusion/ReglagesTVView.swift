// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Réglages de la TV (#582) : ce que proposait le clic sur l'écran — « À propos » (#320) et
/// « Désappairer », confirmé, qui ne fait qu'oublier l'accès sur cette TV (lot 5, #443).
struct ReglagesTVView: View {
    let residence: String
    let retire: () -> Void
    @State private var confirmer = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: MiseTV.joint) {
            Text(EcranDeHall.gestesTitre)
                .styleLibelle()
                .accessibilityAddTraits(.isHeader)
            Text(residence)
                .font(.titre(.title2))
                .foregroundStyle(palette.text)
            BoutonAProposTV()
                .frame(maxWidth: MiseTV.mesure, alignment: .leading)
            Button(EcranDeHall.desappairer, role: .destructive) { confirmer = true }
                .accessibilityIdentifier("hall.desappairer")
            Text(EcranDeHall.desappairerMessage)
                .font(.callout)
                .foregroundStyle(palette.textMuted)
                .frame(maxWidth: MiseTV.mesure, alignment: .leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.bg.ignoresSafeArea())
        .confirmationDialog(EcranDeHall.gestesTitre, isPresented: $confirmer, titleVisibility: .visible) {
            Button(EcranDeHall.desappairer, role: .destructive, action: retire)
                .accessibilityIdentifier("hall.desappairer.confirmer")
        } message: {
            Text(EcranDeHall.desappairerMessage)
        }
        // Un conteneur : posé seul, l'identifiant écraserait celui de chaque bouton.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.reglages")
    }
}
