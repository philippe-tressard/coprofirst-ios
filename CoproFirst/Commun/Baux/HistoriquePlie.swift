// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un historique plié, lu quand on l'ouvre et relu à CHAQUE dépliage : un geste fait entre-temps doit s'y lire
/// (`HistoriquePlie.svelte`, coprofirst#3974, #767). La lecture, son attente, son échec et son vide vivent ici ;
/// l'appelant donne le titre, la route et la forme d'une ligne.
struct HistoriquePlie<Ligne: Sendable, Rangee: View>: View {
    let titre: String
    let vide: String
    let identifiant: String
    /// Change après un geste : un historique resté ouvert se relit.
    var version: AnyHashable = 0
    /// Monte quand un geste s'y écrit d'ici (un commentaire, #820) : l'historique s'ouvre dessus.
    var ouverture = 0
    let charger: @MainActor () async throws -> [Ligne]
    @ViewBuilder let rangee: (Ligne) -> Rangee
    @State private var ouvert = false
    @State private var lignes: [Ligne]?
    @State private var erreur: String?
    @Environment(\.palette) private var palette

    private struct Lecture: Equatable { let ouvert: Bool, version: AnyHashable }

    var body: some View {
        DisclosureGroup(isExpanded: $ouvert) {
            contenu.padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text(lignes.map { "\(titre) (\($0.count))" } ?? titre)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .depliage(
                    ouvert: ouvert, deplier: TextesAccesDuBail.deplier, replier: TextesAccesDuBail.replier)
                .accessibilityIdentifier(identifiant)
        }
        .tint(palette.primary)
        .task(id: Lecture(ouvert: ouvert, version: version)) {
            if ouvert { await lire() }
        }
        .onChange(of: ouverture) { withAnimation(.snappy) { ouvert = true } }
    }

    @ViewBuilder private var contenu: some View {
        if let erreur {
            MessageErreur(texte: erreur) { Task { await lire() } }
        } else if let lignes {
            if lignes.isEmpty {
                Text(vide)
                    .font(.subheadline)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("\(identifiant).vide")
            } else {
                LignesDHistorique(lignes: lignes, rangee: rangee)
            }
        } else {
            ProgressView().accessibilityLabel(Text("Chargement"))
        }
    }

    private func lire() async {
        do {
            lignes = try await charger()
            erreur = nil
        } catch {
            // Replié pendant la lecture : rien à dire, le prochain dépliage relit.
            if !Task.isCancelled { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Les lignes d'un historique, l'une sous l'autre : sous un bail, et sous chaque bail supprimé.
struct LignesDHistorique<Ligne, Rangee: View>: View {
    let lignes: [Ligne]
    @ViewBuilder let rangee: (Ligne) -> Rangee

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(lignes.enumerated()), id: \.offset) { _, ligne in rangee(ligne) }
        }
    }
}

/// « 📁 Historique des badges » d'un bail (`HistoriqueAccesBail.svelte`, #754) : qui a remis ou repris quoi, et
/// quand — dans la feuille des accès du conseil et, d'une résidence qui ne sert pas l'historique du bail entier,
/// sous les baux du bailleur.
struct HistoriqueDesBadges: View {
    var version = 0
    let charger: @MainActor () async throws -> [RemiseAcces]
    @Environment(\.palette) private var palette

    var body: some View {
        HistoriquePlie(
            titre: TextesAccesDuBail.historique, vide: TextesAccesDuBail.historiqueVide,
            identifiant: "bail.historique", version: version, charger: charger, rangee: ligne)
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
}
