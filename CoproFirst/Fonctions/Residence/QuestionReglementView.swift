// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'avis entier sur une question au règlement (la carte dépliée du site) : la
/// mention, puis l'avis. Un avis à renvois se lit en synthèse, fondements et sections
/// pliées (`AvisARenvois`) ; un avis d'avant, section après section — d'après le
/// règlement, ses extraits, d'après les AG, leurs extraits, la synthèse et les réserves.
///
/// 🚩 « Signaler la réponse de l'assistant » (#286, coprofirst#2861 « 2a ») : les magasins
/// exigent qu'une réponse de l'IA se signale sans quitter l'app — si l'installation le sert.
struct QuestionReglementView: View {
    let question: QuestionReglement
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var aSignaler: QuestionReglement?
    @State private var avis = AvisDuGeste()

    var body: some View {
        ScrollViewReader { defilement in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(question.question).font(.titre(.title2)).foregroundStyle(palette.text)
                    PiedQuestion(question: question)
                    Text(mention).font(.footnote).italic().foregroundStyle(palette.textMuted)
                    if installation.sert(.plancher) { signaler }
                    if question.avecRenvois {
                        AvisARenvois(question: question, defilement: defilement)
                    } else {
                        avisDAvant
                    }
                }
                .padding(.horizontal, Mise.marge)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(palette.bg)
        .navigationTitle("Avis sur le règlement")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { PastilleOuSuisJe(installation: installation, cloche: true) }
        .signalementAuConseil($aSignaler) { question, motif in
            Task {
                await avis.agir(avec: parcours.service.signalements, reussite: TextesSignalement.transmis) {
                    try await $0.signalerAuConseil(.questionReglement(question.id), motif: motif, dans: installation)
                }
            }
        }
        .avisEphemere(avis)
    }

    /// Sous la mention de l'IA, là où l'on doute de l'avis — et non en barre : la pastille
    /// « où suis-je » s'y replierait.
    private var signaler: some View {
        Button { aSignaler = question } label: {
            Label("Signaler la réponse de l'assistant", systemImage: "flag").font(.footnote)
        }
        .buttonStyle(.borderless)
        .tint(palette.primary)
        .frame(minHeight: Mise.cible)
        .gesteEnLigne()
        .accessibilityIdentifier("reglement.signaler")
    }

    /// « Posée le … Avis indicatif… Rédigé par …, d'après …. » (`CarteQuestionReglement`).
    private var mention: String {
        let posee = FormatsDuSite.dateHeure(question.poseeLe)
        let texte = Langue.texte("Posée le \(posee). Avis indicatif, qui ne se substitue pas aux actes authentiques.")
        switch (question.modele, question.provenance) {
        case let (modele?, provenance?):
            return texte + " " + Langue.texte("Rédigé par \(modele), d'après \(provenance).")
        case let (modele?, nil): return texte + " " + Langue.texte("Rédigé par \(modele).")
        case let (nil, provenance?): return texte + " " + Langue.texte("Rédigé d'après \(provenance).")
        case (nil, nil): return texte
        }
    }

    /// Un avis d'avant les renvois se rend comme il l'a toujours été (`CarteQuestionReglement`).
    @ViewBuilder
    private var avisDAvant: some View {
        riche(question.reponse)
        section(Langue.texte("D'après le règlement"), question.selonReglement)
        ExtraitsReglementView(titre: Langue.texte("Extraits du règlement"), extraits: question.extraitsReglement)
        section(Langue.texte("D'après les assemblées générales"), question.selonAG)
        ExtraitsReglementView(titre: Langue.texte("Extraits des décisions d'AG"), extraits: question.extraitsAG)
        section(Langue.texte("Synthèse"), question.synthese)
        section(TextesAvis.reserves, question.reserves)
    }

    private func riche(_ html: String) -> some View {
        TexteRiche(html: html).tint(palette.primary).foregroundStyle(palette.text)
    }

    @ViewBuilder
    private func section(_ titre: String, _ html: String?) -> some View {
        if let html, !html.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(titre).font(.headline).foregroundStyle(palette.text).accessibilityAddTraits(.isHeader)
                riche(html)
            }
        }
    }
}
