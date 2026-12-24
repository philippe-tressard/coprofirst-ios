// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'historique plié sous un bail : celui du bail entier, ou celui de ses badges d'une résidence qui ne sert
/// que lui.
struct HistoriqueSousUnBail: View {
    let bail: Bail
    let historique: HistoriqueSousLeBail
    /// Les badges affichés au-dessus : en déplacer un écrit une ligne ici.
    var badges: [AccesDuBail]?
    /// Monte à chaque geste sur les badges, même quand la résidence ne les sert pas sous le bail.
    var version = 0

    private struct Version: Hashable { let bail: Bail, badges: [AccesDuBail]? }

    var body: some View {
        switch historique {
        case .duBail(let historiques):
            HistoriquePlie(
                titre: TextesHistoriqueDuBail.titre, vide: TextesHistoriqueDuBail.vide,
                identifiant: "bail.gestes.\(bail.id)", version: Version(bail: bail, badges: badges),
                charger: { try await historiques.gestes(bail.id) }, rangee: { LigneDeGeste(geste: $0) })
        case .desBadges(let lire):
            HistoriqueDesBadges(version: version) { try await lire(bail) }
        }
    }
}

/// Un geste fait sur un bail (`LignesHistoriqueBail.svelte`) : quoi, ses précisions, par qui et quand.
struct LigneDeGeste: View {
    let geste: GesteDuBail
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: geste.texte).font(.subheadline).foregroundStyle(palette.text)
            ForEach(geste.precisions, id: \.self) { precision in
                Text(verbatim: precision).font(.caption).foregroundStyle(palette.textMuted)
            }
            Text(TextesHistoriqueDuBail.signature(geste)).font(.caption).foregroundStyle(palette.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bail.geste")
    }
}

/// « 📁 Baux supprimés », aux Archives (`BauxSupprimes.svelte`, #767) : un bail supprimé n'a plus de carte où lire
/// ce qui s'y est fait. Rien quand il n'y en a aucun ; un échec se dit.
struct BauxSupprimes: View {
    let historiques: HistoriquesDesBaux
    /// Les baux lus au-dessus : quand leur liste change, un bail a pu être supprimé.
    let version: [Int]
    @State private var baux: [BailSupprime] = []
    @State private var erreur: String?
    @State private var ouvert = false
    @Environment(\.palette) private var palette

    var body: some View {
        // La pile reste quand il n'y a rien à montrer : une vue vide ne lancerait pas la lecture.
        VStack(alignment: .leading, spacing: 12) {
            if let erreur {
                MessageErreur(texte: erreur) { Task { await lire() } }
            } else if !baux.isEmpty {
                liste
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: version) { await lire() }
    }

    private var liste: some View {
        ArchivesRepliees(
            titre: "\(TextesHistoriqueDuBail.supprimes) (\(baux.count))", ouvert: $ouvert, identifiant: "baux.supprimes"
        ) {
            ForEach(baux) { bail in
                Carte {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: bail.lot).font(.headline).foregroundStyle(palette.text)
                            Text(TextesHistoriqueDuBail.supprimeLe(FormatsDuSite.dateCourte(bail.supprimeLe)))
                                .font(.caption)
                                .foregroundStyle(palette.textMuted)
                        }
                        .accessibilityElement(children: .combine)
                        LignesDHistorique(lignes: bail.historique) { LigneDeGeste(geste: $0) }
                    }
                }
            }
        }
    }

    private func lire() async {
        do {
            baux = try await historiques.supprimes()
            erreur = nil
        } catch {
            if !Task.isCancelled {
                erreur = ErreurService.phrase(error, sinon: TextesHistoriqueDuBail.supprimesIllisibles)
            }
        }
    }
}

/// Des cartes repliées sous une liste de baux, leur compte dans le titre : les baux supprimés, les baux terminés du
/// locataire.
struct ArchivesRepliees<Contenu: View>: View {
    let titre: String
    @Binding var ouvert: Bool
    let identifiant: String
    @ViewBuilder let contenu: Contenu
    @Environment(\.palette) private var palette

    var body: some View {
        DisclosureGroup(isExpanded: $ouvert.animation(.snappy)) {
            VStack(alignment: .leading, spacing: 12) { contenu }.padding(.top, 8)
        } label: {
            Text(titre)
                .font(.headline)
                .multilineTextAlignment(.leading)
                .depliage(
                    ouvert: ouvert, deplier: Langue.texte("Déplie la section"),
                    replier: Langue.texte("Replie la section"))
                .accessibilityIdentifier(identifiant)
        }
        .tint(palette.primary)
    }
}
