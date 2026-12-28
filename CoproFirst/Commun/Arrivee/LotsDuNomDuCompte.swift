// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les lots à confirmer d'UN compte (`LotsDuNom.svelte`), à sa validation et sur sa fiche. `nil` à la
/// construction : la résidence ne les sert pas, et l'app ne demande rien.
@MainActor
@Observable
final class LotsDuNomDuCompte {
    let compte: Int
    private let service: any ServiceLotsDuNom
    private let installation: Installation
    private(set) var lus: LotsDuNom?
    private(set) var erreur: String?
    private(set) var enCours = false
    /// Les lots que le conseil dit être à cette personne : aucun d'avance.
    var retenus: Set<Int> = []

    init?(compte: Int, service: any Sendable, installation: Installation) {
        guard let service = installation.lotsDuNom(par: service) else { return nil }
        self.compte = compte
        self.service = service
        self.installation = installation
    }

    /// Ce que la validation dit au serveur : les lots cochés, aucun compris ; `nil` tant que la liste n'est pas
    /// montrée — il annonce alors qu'il reste des lots à confirmer.
    var montres: [Int]? { lus == nil ? nil : retenus.sorted() }

    /// Rien à montrer : aucun lot en attente, ou la liste pas encore lue.
    var vide: Bool { erreur == nil && lus?.lots.isEmpty != false }

    func lire() async {
        do {
            poser(try await service.lotsDuNom(duCompte: compte, dans: installation))
        } catch {
            guard lus == nil, !Task.isCancelled else { return }
            withAnimation(.snappy) { erreur = ErreurService.phrase(error, sinon: TextesArrivee.lotsDuNomIllisibles) }
        }
    }

    func rattacher() async throws {
        enCours = true
        defer { enCours = false }
        poser(
            try await relireSiRefuse {
                try await service.confirmer(lotsDuNom: retenus.sorted(), duCompte: compte, dans: installation)
            })
    }

    /// Le geste qui envoie les lots cochés, ici ou à la validation : refusé, la liste se relit sur place, et restent
    /// cochés ceux qui sont encore proposés.
    func relireSiRefuse<Rendu>(_ geste: () async throws -> Rendu) async throws -> Rendu {
        try await ErreurService.relisant(lire, siRefuse: geste)
    }

    private func poser(_ neufs: LotsDuNom) {
        withAnimation(.snappy) {
            lus = neufs
            erreur = nil
            retenus.formIntersection(neufs.lots.map(\.id))
        }
    }
}

/// La phrase, les lots à cocher, puis qui d'autre porte ce nom : les mêmes à la validation et sur la fiche. La
/// phrase est AVANT les lots : un homonyme se sait avant de cocher.
struct ChoixDesLotsDuNom: View {
    @Bindable var lots: LotsDuNomDuCompte
    @Environment(\.palette) private var palette

    var body: some View {
        if let erreur = lots.erreur {
            Text(erreur).font(.subheadline).foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("lots-du-nom.illisibles")
        } else if let lus = lots.lus, !lus.lots.isEmpty {
            LotsProposes(
                phrase: lus.homonyme ? TextesArrivee.lotsDUnHomonyme : TextesArrivee.lotsDuNomAide,
                lots: lus.lots, retenus: $lots.retenus, identifiant: "lots-du-nom")
            if !lus.porteurs.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(TextesArrivee.portentAussiCeNom)
                    ForEach(Array(lus.porteurs.enumerated()), id: \.offset) { _, porteur in
                        Text([porteur.nom, porteur.lesLots].joined(separator: Separateur.tiret))
                            .foregroundStyle(palette.text)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(palette.textMuted)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("lots-du-nom.porteurs")
            }
        }
    }
}

extension LotsDuNom.Porteur {
    var lesLots: String { lots.isEmpty ? TextesFiches.aucunLot : lots.joined(separator: ", ") }
}

/// Des lots du fichier du syndic à cocher (`LignesProposees.svelte`) : la consigne, puis les lots, le nom du
/// fichier à côté, jamais cochés d'avance.
struct LotsProposes: View {
    let phrase: String
    let lots: [LotPropose]
    @Binding var retenus: Set<Int>
    let identifiant: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(phrase).font(.subheadline).foregroundStyle(palette.textMuted)
        ForEach(lots) { lot in
            let coche = retenus.contains(lot.id)
            LigneACocher(coche: coche, identifiant: "\(identifiant).\(lot.id)") {
                if coche { retenus.remove(lot.id) } else { retenus.insert(lot.id) }
            } contenu: {
                Text([lot.nomDuLot, lot.nomDuFichier].joined(separator: Separateur.tiret))
                    .foregroundStyle(palette.text)
            }
        }
    }
}

/// Sur la fiche d'une personne au compte actif, sous ses lots (`LotsDuNomARattacher.svelte`) : rien quand il n'y
/// en a pas. La fiche les lit.
struct LotsDuNomARattacher: View {
    let lots: LotsDuNomDuCompte
    let avis: AvisDuGeste
    /// Relire la fiche : les lots rattachés y paraissent.
    let relire: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        if !lots.vide {
            Carte {
                VStack(alignment: .leading, spacing: 8) {
                    Text(TextesArrivee.lotsDuNom).font(.headline).foregroundStyle(palette.text)
                    ChoixDesLotsDuNom(lots: lots)
                    if lots.erreur == nil { bouton }
                }
            }
        }
    }

    private var bouton: some View {
        Button(TextesArrivee.rattacher) {
            Task {
                await avis.agir(avec: lots, reussite: TextesArrivee.lotsDuNomRattaches, apres: relire) {
                    try await $0.rattacher()
                }
            }
        }
        .buttonStyle(.plein)
        .disabled(lots.enCours || lots.retenus.isEmpty)
        .gesteEnLigne()
        .accessibilityIdentifier("lots-du-nom.rattacher")
    }
}
