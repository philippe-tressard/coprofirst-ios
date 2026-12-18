// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le bandeau « 📌 Épinglé » de la Liste : les affaires épinglées, mises à part en tête
/// (`BandeauEpingle` du site, arbitrage n° 94, coprofirst#3713, #701).
///
/// Signalé à l'écran sur le site : « on ne comprend pas que ces 2 affaires sont épinglées ».
/// Registre volontairement CALME, comme le site : ni rouge ni alerte — le gris des libellés
/// et le bleu de la charte, un liseré à gauche qui court du titre à la dernière épinglée.
/// Chaque carte reste une rangée de la liste (balayer, menu contextuel) : le bandeau se
/// dessine en FOND de ces rangées, jamais en une rangée qui les envelopperait.
enum BandeauEpingle {
    static let identifiant = "affaires.epingle"

    /// Le titre du bandeau, en capitales.
    struct Titre: View {
        @Environment(\.palette) private var palette

        var body: some View {
            HStack(spacing: 6) {
                Image(systemName: "pin.fill")
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                Text("Épinglé")
            }
            .styleLibelle()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(BandeauEpingle.identifiant)
        }
    }

    /// Le fond d'une rangée du bandeau : le liseré bleu, au bord de la marge.
    struct Fond: View {
        @Environment(\.palette) private var palette

        var body: some View {
            palette.primary
                .frame(width: 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.leading, Mise.marge / 2 - 2)
                .accessibilityHidden(true)
        }
    }
}
