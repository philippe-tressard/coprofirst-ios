// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La feuille d'un geste qui laisse un mot daté (`GesteCommente.svelte`, #820) : rendre un lot, le retirer, commenter
/// un bail. Ce mot sert de preuve aux deux parties : elle dit, avant l'envoi, qui le lira et qu'il ne se modifie pas.
/// Le site l'ouvre dans la carte ; l'app, dans une feuille (divergence déclarée, `ux-patterns-ios`).
struct GesteCommenteView: View {
    let retours: RetoursDeLots
    /// Le geste est enregistré.
    let fait: () -> Void
    @State private var saisie: SaisieDuGeste
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var ecrit: Bool
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    init(geste: GesteCommente, retours: RetoursDeLots, fait: @escaping () -> Void) {
        self.retours = retours
        self.fait = fait
        _saisie = State(initialValue: SaisieDuGeste(geste))
    }

    var body: some View {
        let geste = saisie.geste
        FeuilleDeSaisie(titre: geste.titre, erreur: erreur) {
            if let question = geste.question {
                Section { Text(verbatim: question).accessibilityIdentifier("retour.question") }
            }
            if !geste.motifs.isEmpty { motifs(geste.motifs) }
            Section {
                TextField(TextesRetourDeLot.commentaire, text: $saisie.commentaire, axis: .vertical)
                    .lineLimit(3...8)
                    .focused($ecrit)
                    .onChange(of: saisie.commentaire) { _, texte in
                        let borne = SaisieDuGeste.borne(texte)
                        if borne != texte { saisie.commentaire = borne }
                    }
                    .accessibilityIdentifier("retour.commentaire")
            } header: {
                Text(
                    geste.commentaireRequis ? TextesRetourDeLot.commentaire : TextesRetourDeLot.commentaireFacultatif)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(TextesRetourDeLot.aide)
                    if let manque = saisie.manque {
                        Text(manque).foregroundStyle(palette.text).accessibilityIdentifier("retour.manque")
                    }
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: geste.libelle, actif: saisie.manque == nil, identifiant: "retour.envoyer",
                envoyer: envoyer)
        }
        .disabled(envoi)
        .interactiveDismissDisabled(envoi)
        .onAppear { ecrit = geste.commentaireRequis }
    }

    private func motifs(_ motifs: [MotifDuRetour]) -> some View {
        Section(TextesRetourDeLot.motif) {
            ForEach(motifs, id: \.self) { motif in
                LigneACocher(coche: saisie.motif == motif, identifiant: "retour.motif.\(motif.rawValue)") {
                    saisie.motif = motif
                } contenu: {
                    Text(motif.libelle).foregroundStyle(palette.text)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: saisie.motif)
    }

    private func envoyer() async {
        guard saisie.manque == nil else { return }
        envoi = true
        defer { envoi = false }
        do {
            try await retours.envoyer(saisie)
            fait()
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
