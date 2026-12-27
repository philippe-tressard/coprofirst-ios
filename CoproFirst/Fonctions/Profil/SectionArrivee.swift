// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Mon profil › « Votre arrivée ou votre achat » (`MonArrivee.svelte`, coprofirst#4130, #837) : ce que la
/// personne a déclaré, qu'elle complète, corrige ou efface. Tout est facultatif : rien ne la relance, et une
/// lecture impossible ne montre pas la section.
struct SectionArrivee: View {
    let questions: QuestionsDArrivee
    @Binding var lue: ArriveeDeclaree?
    let service: any ServiceArrivee
    let installation: Installation
    /// La phrase qui suit un geste, dite par le Profil.
    let dire: (String) -> Void
    @State private var aRepondre: ArriveeDeclaree?
    @State private var enregistre = false
    @State private var effacer = false
    @State private var enCours = false
    @Environment(\.palette) private var palette

    var body: some View {
        if let lue {
            Section {
                reponses(lue).listRowBackground(palette.surface)
            } header: {
                Text(TextesArrivee.titre).styleLibelle()
            }
        }
    }

    @ViewBuilder private func reponses(_ lue: ArriveeDeclaree) -> some View {
        if lue.renseignee {
            ForEach(lue.lignes(questions, pourLeConseil: false)) { ligne in
                LabeledContent(ligne.libelle, value: ligne.valeur)
            }
            if lue.traitee {
                Text(TextesArrivee.traitees).font(.footnote).foregroundStyle(palette.textMuted)
            }
        } else {
            Text(TextesArrivee.invitation)
                .font(.subheadline)
                .foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("profil.arrivee.invitation")
        }
        Button(lue.renseignee ? TextesArrivee.modifier : TextesArrivee.repondre) { aRepondre = lue }
            .disabled(enCours)
            .gesteEnLigne()
            .accessibilityIdentifier("profil.arrivee.repondre")
            .sheet(item: $aRepondre, onDismiss: refermee) { lue in
                FeuilleArrivee(questions: questions, lue: lue, parLeConseil: false) { envoyee in
                    poser(try await service.repondre(envoyee, dans: installation))
                    enregistre = true
                }
                .feuilleACrans()
            }
        if lue.renseignee {
            Button(TextesArrivee.effacer, role: .destructive) { effacer = true }
                .disabled(enCours)
                .gesteEnLigne()
                .accessibilityIdentifier("profil.arrivee.effacer")
                .confirmationDialog(TextesArrivee.effacer, isPresented: $effacer, titleVisibility: .visible) {
                    Button(TextesArrivee.effacer, role: .destructive) { Task { await toutEffacer() } }
                        .accessibilityIdentifier("profil.arrivee.effacer.confirmer")
                } message: {
                    Text(TextesArrivee.effacerQuestion)
                }
        }
    }

    private func poser(_ neuve: ArriveeDeclaree) { withAnimation(.snappy) { lue = neuve } }

    /// La phrase attend la fermeture de la feuille : dite avant, son alerte ne s'ouvrait pas.
    private func refermee() {
        guard enregistre else { return }
        enregistre = false
        dire(TextesArrivee.enregistrees)
    }

    private func toutEffacer() async {
        enCours = true
        defer { enCours = false }
        do {
            poser(try await service.repondre(.init(), dans: installation))
            dire(TextesArrivee.effacees)
        } catch {
            dire(ErreurService.depuis(error).phrase)
        }
    }
}
