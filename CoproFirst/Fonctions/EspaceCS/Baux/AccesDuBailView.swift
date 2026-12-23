// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Accès — … » (`ModaleAccesBail.svelte`, #754, coprofirst#3934) : les badges et télécommandes du lot
/// d'un bail, que le conseil confie au locataire ou reprend, et leur historique. Les recommandés sont
/// retenus d'office, comme « 🪄 Auto » du site : un toucher suffit. Un copropriétaire inscrit sur le lot
/// décide seul : la feuille se lit alors sans geste (`acces_par_le_conseil`, servi).
struct AccesDuBailView: View {
    let bail: Bail
    let installation: Installation
    let service: any ServiceAccesDuBail
    @State private var choix: ChoixDesAcces?
    @State private var erreur: String?
    @State private var envoi = false
    /// Monte à chaque geste : l'historique déjà ouvert se relit.
    @State private var version = 0
    @State private var toutReprendre = false
    @State private var avis = AvisDuGeste()
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    var body: some View {
        FeuilleDeSaisie(titre: TextesAccesDuBail.titre(bail.nomLocataire), erreur: erreur) {
            if let choix {
                badges(choix)
            } else if erreur == nil {
                Section { ProgressView().frame(maxWidth: .infinity).accessibilityLabel(Text("Chargement")) }
            }
            Section {
                HistoriqueDesBadges(version: version) {
                    try await service.historique(bail: bail.id, vuPar: .conseil, dans: installation)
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
        Section {
            if choix.liste.isEmpty {
                Text(TextesAccesDuBail.aucun).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            ForEach(choix.liste) { acces in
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
                agir(TextesAccesDuBail.transferes) {
                    try await service.remettre(BadgesDesignes(aTransferer), bail: bail.id, dans: installation)
                }
            }
            .fontWeight(.semibold)
            .gesteEnLigne()
            .accessibilityIdentifier("bail.acces.transferer")
        }
    }

    private func rendre(_ badges: BadgesDesignes?) {
        agir(TextesAcces.accesRecuperes) {
            try await service.rendre(badges, bail: bail.id, dans: installation)
        }
    }

    /// Le geste, sa phrase, puis la relecture : la réponse du serveur ne redit pas ce qui reste
    /// transférable (`eligible_transfert` y vaut faux), la liste si.
    private func agir(_ reussite: String, _ geste: @escaping () async throws -> Void) {
        envoi = true
        Task {
            defer { envoi = false }
            do {
                try await geste()
                avis.dire(reussite)
                version += 1
                await lire()
            } catch {
                avis.dire(ErreurService.depuis(error).phrase, ton: .error)
            }
        }
    }

    /// Un échec se dit AVANT le vide : « aucun badge » ne s'affirme que lu.
    private func lire() async {
        do {
            let liste = try await service.accesDuLot(bail: bail.id, dans: installation)
            withAnimation(.snappy) {
                choix = ChoixDesAcces(
                    bail: bail.id, lectureSeule: !bail.accesParLeConseil, liste: liste, preselection: choix == nil)
                erreur = nil
            }
        } catch {
            if !Task.isCancelled { withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase } }
        }
    }
}

/// Un badge du lot : son code, le lot d'où il vient, son état, où il est.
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
                PastilleTeinte(
                    libelle: acces.chezLocataire ? TextesAccesDuBail.chezLocataire : TextesAccesDuBail.chezBailleur,
                    badge: acces.chezLocataire ? "badge-yellow" : "badge-blue", compacte: true)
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
