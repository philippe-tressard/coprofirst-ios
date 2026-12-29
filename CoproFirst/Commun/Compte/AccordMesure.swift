// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes de la question de la mesure d'audience, au mot près ceux du site (`AccordMesure.svelte`,
/// `QuestionMesure.svelte`, `TelemetrieRGPD.svelte`, coprofirst 4.65.0) ; l'anglais est le sien. Ne rien
/// reformuler sans accord. `anonyme` : la résidence compte un « Non » sans le nom (#871) ; ailleurs, les
/// textes d'avant, qui disent ce qu'elle fait — à retirer quand le plancher atteint 4.65.0.
enum TextesMesure {
    static var titre: String { Langue.texte("Mesure d’audience") }

    static var question: String {
        Langue.texte(
            """
            Acceptez-vous que les pages que vous ouvrez soient rattachées à votre compte ? L'administration du \
            site voit alors qui utilise le site et quels comptes ne viennent plus. Ces données restent sur le \
            site et ne sont jamais partagées avec des tiers.
            """)
    }

    static func suites(anonyme: Bool) -> String {
        anonyme
            ? Langue.texte(
                """
                Si vous répondez « Non », vos visites sont seulement comptées, sans votre nom, et ce qui était \
                rattaché à votre compte est effacé. Vous pouvez changer d’avis dans votre profil.
                """)
            : Langue.texte(
                """
                Si vous répondez « Non », plus rien n’est mesuré et ce qui était rattaché à votre compte est effacé. \
                Rien d’autre ne change sur le site. Vous pouvez changer d’avis à tout moment dans votre profil.
                """)
    }

    /// À quoi sert un « Oui » (coprofirst#4255) : dit, sans presser.
    static var aide: String {
        Langue.texte(
            """
            Votre accord aide à voir ce qui sert vraiment et à améliorer le site. Sans ces informations, ce sera \
            plus difficile. Vous restez libre de votre réponse.
            """)
    }

    static func note(anonyme: Bool) -> String {
        anonyme
            ? Langue.texte(
                """
                Les erreurs, les durées d'affichage et les formulaires ouverts ou envoyés sont comptés sans lien avec \
                votre compte.
                """)
            : Langue.texte(
                """
                Les erreurs, les durées d'affichage et les formulaires ouverts ou envoyés sont comptés sans lien avec \
                votre compte, sauf si vous refusez : plus rien n'est alors envoyé tant que vous êtes connecté.
                """)
    }

    /// Au-dessus des réponses, à qui avait répondu avant que « Non » change de sens.
    static var reposee: String {
        Langue.texte(
            """
            La mesure d’audience change : avec « Non », vos visites sont désormais comptées de façon anonyme. \
            Merci de répondre à nouveau.
            """)
    }

    static var plusTard: String { Langue.texte("Plus tard") }
    static var echec: String { Langue.texte("Erreur lors de la mise à jour.") }
    static var votreReponse: String { Langue.texte("Votre réponse") }
    static func oui(anonyme: Bool) -> String {
        anonyme ? Langue.texte("Oui, avec mon nom") : Langue.texte("Oui, j’accepte")
    }

    static func non(anonyme: Bool) -> String {
        anonyme ? Langue.texte("Non, anonyme") : Langue.texte("Non, je refuse")
    }

    static func enregistree(_ accepte: Bool, anonyme: Bool) -> String {
        if accepte { return Langue.texte("Votre accord est enregistré.") }
        return anonyme
            ? Langue.texte(
                "C’est noté : vos visites sont comptées sans votre nom, et vos données de navigation sont effacées.")
            : Langue.texte("Votre refus est enregistré, et vos données de navigation sont effacées.")
    }
}

/// Ce que la question dit : la même à l'ouverture et au Profil.
struct TexteAccordMesure: View {
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(TextesMesure.question).accessibilityIdentifier("mesure.question")
            Text(TextesMesure.suites(anonyme: parcours.mesureAnonyme))
            Text(TextesMesure.aide).accessibilityIdentifier("mesure.aide")
        }
        .foregroundStyle(palette.text)
    }
}

/// Les deux réponses (#858). « Oui » et « Non » ont la même apparence, et rien n'est choisi d'avance : refuser
/// doit être aussi simple qu'accepter (RGPD art. 7-3).
struct ReponsesMesureView: View {
    let installation: Installation
    /// La phrase à dire, une fois la réponse enregistrée.
    let repondu: (String) -> Void
    /// « Plus tard », à l'ouverture seulement : ni une réponse ni un refus (coprofirst#4287).
    var plusTard: (() -> Void)?
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var envoi = false
    @State private var erreur: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 8) {
                reponse(true, TextesMesure.oui(anonyme: parcours.mesureAnonyme), "mesure.oui")
                reponse(false, TextesMesure.non(anonyme: parcours.mesureAnonyme), "mesure.non")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(TextesMesure.votreReponse)
            if let plusTard {
                Button(action: plusTard) {
                    Text(TextesMesure.plusTard)
                        .font(.subheadline)
                        .underline()
                        .frame(maxWidth: .infinity, minHeight: Mise.cible)
                        .contentShape(.rect)
                }
                .buttonStyle(StyleAppui())
                .foregroundStyle(palette.textMuted)
                .disabled(envoi)
                .gesteEnLigne()
                .accessibilityIdentifier("mesure.plusTard")
            }
            if let erreur { Text(erreur).font(.footnote).foregroundStyle(palette.danger) }
        }
    }

    /// La réponse enregistrée, ou `nil` tant qu'il n'y en a pas.
    private var donnee: Bool? {
        guard let profil = parcours.ouverteAJour?.profil, profil.mesureADemander == false,
            profil.mesureMuette != true
        else { return nil }
        return profil.refusMesure != true
    }

    private func reponse(_ accepte: Bool, _ libelle: String, _ identifiant: String) -> some View {
        Button {
            Task { await repondre(accepte) }
        } label: {
            HStack(spacing: 8) {
                if donnee == accepte { Image(systemName: "checkmark").accessibilityHidden(true) }
                Text(libelle)
            }
        }
        .buttonStyle(StyleBouton(genre: .contour))
        .accessibilityAddTraits(donnee == accepte ? .isSelected : [])
        .accessibilityIdentifier(identifiant)
        .disabled(envoi)
        .gesteEnLigne()
    }

    private func repondre(_ accepte: Bool) async {
        envoi = true
        defer { envoi = false }
        erreur = nil
        let anonyme = parcours.mesureAnonyme
        do {
            try await parcours.repondreMesure(accepte, dans: installation)
            repondu(TextesMesure.enregistree(accepte, anonyme: anonyme))
        } catch {
            erreur = ErreurService.phrase(error, sinon: TextesMesure.echec)
        }
    }
}

/// La question et ses deux réponses, au Profil.
struct AccordMesureView: View {
    let installation: Installation
    let repondu: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TexteAccordMesure()
            ReponsesMesureView(installation: installation, repondu: repondu)
        }
    }
}

/// La question posée à l'ouverture quand le serveur le dit. La fermer n'est pas répondre : elle ne revient plus
/// (coprofirst#4255). Les deux réponses restent au bas, à l'écran, pendant que le texte défile.
private struct QuestionMesure: ViewModifier {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var avis = AvisDuGeste()
    /// La fenêtre est partie : la phrase qu'on lui devait ne s'attend plus.
    @State private var partie = false

    private var posee: Binding<Bool> {
        Binding(
            get: { parcours.mesureAPoser(installation) },
            set: { if !$0 { parcours.fermerQuestionMesure(installation) } })
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: posee, onDismiss: fermee) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if parcours.ouverteAJour?.profil?.questionMesureReposee == true {
                                Text(TextesMesure.reposee)
                                    .bold()
                                    .foregroundStyle(palette.text)
                                    .accessibilityIdentifier("mesure.reposee")
                            }
                            TexteAccordMesure()
                            Divider()
                            Text(TextesDroits.titre).font(.headline).foregroundStyle(palette.text)
                            TexteDesDroits(installation: installation)
                                .tint(palette.primary)
                        }
                        .padding(Mise.marge)
                        .largeurDeLecture()
                    }
                    .safeAreaInset(edge: .bottom) {
                        // Elle part dès la réponse notée, avant la relecture : sur un réseau lent, la phrase
                        // arrive après elle et se dit aussitôt.
                        ReponsesMesureView(
                            installation: installation,
                            repondu: { if partie { avis.dire($0) } else { avis.direApresFermeture($0) } },
                            plusTard: installation.sert(.questionPlusTard)
                                ? { parcours.reporterQuestionMesure(installation) } : nil)
                            .padding(Mise.marge)
                            .largeurDeLecture()
                            .background(palette.bg)
                    }
                    .fondDePage()
                    .barreDeFeuille()
                    .navigationTitle(TextesMesure.titre)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fermer") { parcours.fermerQuestionMesure(installation) }
                                .accessibilityIdentifier("mesure.fermer")
                        }
                    }
                }
                .presentationDragIndicator(.visible)
                .onAppear { partie = false }
            }
            .avisEphemere(avis)
    }

    private func fermee() {
        partie = true
        avis.feuilleFermee()
    }
}

extension View {
    func questionMesure(_ installation: Installation) -> some View {
        modifier(QuestionMesure(installation: installation))
    }
}
