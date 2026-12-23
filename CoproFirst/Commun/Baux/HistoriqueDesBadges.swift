// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « 📁 Historique des badges » d'un bail (`HistoriqueAccesBail.svelte`, #754) : qui a remis ou repris
/// quoi, et quand. Plié, lu au premier dépliage. Écrit une fois pour la feuille des accès du conseil et,
/// sous l'inventaire, pour les baux du bailleur.
struct HistoriqueDesBadges: View {
    /// Change après un geste : un historique déjà lu se relit.
    var version = 0
    let charger: @MainActor () async throws -> [RemiseAcces]
    @State private var ouvert = false
    @State private var lignes: [RemiseAcces]?
    @State private var versionLue: Int?
    @State private var erreur: String?
    @Environment(\.palette) private var palette

    private struct Lecture: Equatable { let ouvert: Bool, version: Int }

    var body: some View {
        DisclosureGroup(isExpanded: $ouvert) {
            contenu.padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text(TextesAccesDuBail.historique)
                .font(.subheadline.weight(.semibold))
                .depliage(
                    ouvert: ouvert, deplier: TextesAccesDuBail.deplier, replier: TextesAccesDuBail.replier)
                .accessibilityIdentifier("bail.historique")
        }
        .tint(palette.primary)
        .task(id: Lecture(ouvert: ouvert, version: version)) {
            if ouvert, versionLue != version { await lire() }
        }
    }

    @ViewBuilder private var contenu: some View {
        if let erreur {
            MessageErreur(texte: erreur) { Task { await lire() } }
        } else if let lignes {
            if lignes.isEmpty {
                Text(TextesAccesDuBail.historiqueVide).font(.subheadline).foregroundStyle(palette.textMuted)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(lignes.enumerated()), id: \.offset) { _, remise in ligne(remise) }
                }
            }
        } else {
            ProgressView().accessibilityLabel(Text("Chargement"))
        }
    }

    private func ligne(_ remise: RemiseAcces) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(remise.code).font(.subheadline.monospaced()).foregroundStyle(palette.text)
            Text(TextesAccesDuBail.geste(remise) + Separateur.point + FormatsDuSite.dateHeure(remise.le))
                .font(.caption)
                .foregroundStyle(palette.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bail.historique.\(remise.geste)")
    }

    private func lire() async {
        do {
            lignes = try await charger()
            versionLue = version
            erreur = nil
        } catch {
            // Replié pendant la lecture : rien à dire, le prochain dépliage relit.
            if !Task.isCancelled { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
