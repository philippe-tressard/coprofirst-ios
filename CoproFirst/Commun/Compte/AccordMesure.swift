// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes de la question de la mesure d'audience, au mot près ceux du site (`AccordMesure.svelte`,
/// `TelemetrieRGPD.svelte`, coprofirst 4.63.0) ; l'anglais est le sien. Ne rien reformuler sans accord.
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

    static var suites: String {
        Langue.texte(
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

    static var note: String {
        Langue.texte(
            """
            Les erreurs, les durées d'affichage et les formulaires ouverts ou envoyés sont comptés sans lien avec \
            votre compte, sauf si vous refusez : plus rien n'est alors envoyé tant que vous êtes connecté.
            """)
    }

    static var echec: String { Langue.texte("Erreur lors de la mise à jour.") }
    static var votreReponse: String { Langue.texte("Votre réponse") }
    static var oui: String { Langue.texte("Oui, j’accepte") }
    static var non: String { Langue.texte("Non, je refuse") }

    static func enregistree(_ accepte: Bool) -> String {
        accepte
            ? Langue.texte("Votre accord est enregistré.")
            : Langue.texte("Votre refus est enregistré, et vos données de navigation sont effacées.")
    }
}

/// Ce que la question dit : la même à l'ouverture et au Profil.
struct TexteAccordMesure: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(TextesMesure.question).accessibilityIdentifier("mesure.question")
            Text(TextesMesure.suites)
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
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var envoi = false
    @State private var erreur: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 8) {
                reponse(true, TextesMesure.oui, "mesure.oui")
                reponse(false, TextesMesure.non, "mesure.non")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(TextesMesure.votreReponse)
            if let erreur { Text(erreur).font(.footnote).foregroundStyle(palette.danger) }
        }
    }

    /// La réponse enregistrée, ou `nil` tant qu'il n'y en a pas.
    private var donnee: Bool? {
        guard let profil = parcours.ouverteAJour?.profil, profil.mesureADemander == false else { return nil }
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
        do {
            try await parcours.repondreMesure(accepte, dans: installation)
            repondu(TextesMesure.enregistree(accepte))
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
                        ReponsesMesureView(installation: installation) {
                            if partie { avis.dire($0) } else { avis.direApresFermeture($0) }
                        }
                            .padding(Mise.marge)
                            .largeurDeLecture()
                            .background(palette.bg)
                    }
                    .background(palette.bg)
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
