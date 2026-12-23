// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Accès — … » (`ModaleAccesBail.svelte`, #754, #770, coprofirst#3934) : les badges et télécommandes qu'un bail
/// peut recevoir, qu'on confie au locataire ou reprend, et leur historique. Le bailleur y choisit parmi TOUS ses
/// lots, qu'il filtre ; le conseil, parmi ceux du lot. Les recommandés sont retenus d'office : un toucher suffit. Au
/// conseil, un copropriétaire inscrit sur le lot décide seul : la feuille se lit alors sans geste
/// (`LecteurDuBail.decide`).
struct AccesDuBailView: View {
    let bail: Bail
    let sous: BadgesSousLesBaux
    /// Les lots retenus du filtre : ce qui s'AFFICHE, jamais ce qui est coché. Gardé d'une relecture à l'autre.
    @State private var lots: Set<Int> = []
    @State private var choix: ChoixDesAcces?
    @State private var erreur: String?
    @State private var envoi = false
    /// Monte à chaque geste : l'historique déjà ouvert se relit.
    @State private var version = 0
    @State private var toutReprendre = false
    @State private var avis = AvisDuGeste()
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    private var service: any ServiceAccesDuBail { sous.service }
    private var installation: Installation { sous.installation }

    var body: some View {
        FeuilleDeSaisie(titre: TextesAccesDuBail.titre(bail.nomLocataire), erreur: erreur) {
            if let choix {
                badges(choix)
            } else if erreur == nil {
                Section { ProgressView().frame(maxWidth: .infinity).accessibilityLabel(Text("Chargement")) }
            }
            Section {
                HistoriqueDesBadges(version: version) {
                    try await service.historique(bail: bail.id, vuPar: sous.lecteur, dans: installation)
                }
            }
        } barre: {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { fermer() }.accessibilityIdentifier("bail.acces.fermer")
            }
            ToolbarItemGroup(placement: .bottomBar) { gestes }
        }
        .disabled(envoi)
        .avisEphemere(avis)
        .confirmationDialog(
            TextesAccesDuBail.toutRecupererQuestion, isPresented: $toutReprendre, titleVisibility: .visible
        ) {
            Button(TextesAcces.toutRecuperer) { rendre(nil) }.accessibilityIdentifier("bail.acces.tout.confirmer")
            Button(TextesAcces.annuler, role: .cancel) {}
        }
        .task { await lire() }
    }

    @ViewBuilder private func badges(_ choix: ChoixDesAcces) -> some View {
        if choix.lectureSeule {
            Section {
                Text(TextesAccesDuBail.leCoproprietaireDecide)
                    .font(.subheadline)
                    .encartAvertissement()
                    .listRowInsets(EdgeInsets())
            }
            .listRowBackground(Color.clear)
        }
        if choix.lotsSource.count > 1 { filtre(choix.lotsSource) }
        Section {
            if choix.liste.isEmpty {
                Text(TextesAccesDuBail.aucun).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            ForEach(choix.visibles(lots)) { acces in
                LigneACocher(
                    coche: choix.retenable(acces) ? choix.retenus.contains(acces.id) : nil,
                    identifiant: "bail.acces.\(acces.id)", basculer: { self.choix?.basculer(acces) },
                    contenu: { LigneAccesDuBail(acces: acces) })
            }
        }
        if choix.recommandes || !choix.retenus.isEmpty || choix.toutRecuperable {
            Section {
                if choix.recommandes {
                    Button(TextesAccesDuBail.preselection) { self.choix?.retenirLesRecommandes() }
                }
                if !choix.retenus.isEmpty {
                    Button(TextesAccesDuBail.effacer) { self.choix?.toutLacher() }
                }
                if choix.toutRecuperable {
                    Button(TextesAcces.toutRecuperer) { toutReprendre = true }
                        .gesteEnLigne()
                        .accessibilityIdentifier("bail.acces.tout")
                }
            }
            .tint(palette.primary)
        }
    }

    /// « Filtrer lots source » : plusieurs à la fois, aucun les montre tous.
    private func filtre(_ sources: [LotSource]) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesAccesDuBail.filtrerLesLots).font(.subheadline).foregroundStyle(palette.textMuted)
                FlowCapsules {
                    ForEach(sources) { lot in
                        Pastille(libelle: lot.libelle, retenue: lots.contains(lot.id)) {
                            withAnimation(.snappy) { lots.formSymmetricDifference([lot.id]) }
                        }
                        .accessibilityIdentifier("bail.acces.lot.\(lot.id)")
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: lots)
        }
    }

    /// Ce que la sélection permet, sous le pouce : récupérer, transférer.
    @ViewBuilder private var gestes: some View {
        if let aRecuperer = choix?.aRecuperer, !aRecuperer.isEmpty {
            Button(TextesAccesDuBail.recuperer(aRecuperer.count)) { rendre(BadgesDesignes(aRecuperer)) }
                .gesteEnLigne()
                .accessibilityIdentifier("bail.acces.recuperer")
        }
        Spacer()
        if let aTransferer = choix?.aTransferer, !aTransferer.isEmpty {
            Button(TextesAccesDuBail.transferer(aTransferer.count)) {
                agir {
                    TextesAccesDuBail.transferes(
                        try await service.remettre(
                            BadgesDesignes(aTransferer), bail: bail.id, par: sous.lecteur, dans: installation
                        ).count)
                }
            }
            .fontWeight(.semibold)
            .gesteEnLigne()
            .accessibilityIdentifier("bail.acces.transferer")
        }
    }

    private func rendre(_ badges: BadgesDesignes?) {
        agir {
            TextesAcces.recuperes(
                try await service.rendre(badges, bail: bail.id, par: sous.lecteur, dans: installation).count)
        }
    }

    /// Le geste, la phrase qui suit sa réponse, puis la relecture : la réponse du serveur ne redit pas ce qui reste
    /// transférable (`eligible_transfert` y vaut faux), la liste si.
    private func agir(_ geste: @escaping () async throws -> PhraseAvis) {
        envoi = true
        Task {
            defer { envoi = false }
            guard await avis.annoncer(geste) else { return }
            version += 1
            await lire()
        }
    }

    /// Un échec se dit AVANT le vide : « aucun badge » ne s'affirme que lu.
    private func lire() async {
        do {
            let liste = try await service.acces(bail: bail.id, vuPar: sous.lecteur, dans: installation)
            withAnimation(.snappy) {
                choix = ChoixDesAcces(
                    bail: BailDesBadges(bail, dans: installation), lectureSeule: !sous.lecteur.decide(bail),
                    liste: liste, preselection: choix == nil)
                erreur = nil
            }
        } catch {
            if !Task.isCancelled { withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase } }
        }
    }
}

/// Un badge : son code, le lot d'où il vient, son état, où il est.
private struct LigneAccesDuBail: View {
    let acces: AccesDuBail
    @Environment(\.palette) private var palette

    var body: some View {
        let statut = LibellesAcces.statutAcces(acces.statut)
        VStack(alignment: .leading, spacing: 4) {
            Text(acces.code).font(.subheadline.monospaced()).foregroundStyle(palette.text)
            Text(
                [LibellesAcces.typeAcces(acces.type), acces.lot, acces.typeDuLot].compactMap { $0 }
                    .joined(separator: Separateur.point))
                .font(.caption)
                .foregroundStyle(palette.textMuted)
            FlowCapsules {
                PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                PastilleDuDetenteur(acces: acces)
                if acces.recommande {
                    PastilleTeinte(libelle: TextesAccesDuBail.recommande, badge: "badge-green", compacte: true)
                }
            }
            if let motif = acces.motif, !acces.recommande {
                Text(motif).font(.caption).foregroundStyle(palette.textMuted)
            }
        }
        .padding(.vertical, 4)
    }
}
