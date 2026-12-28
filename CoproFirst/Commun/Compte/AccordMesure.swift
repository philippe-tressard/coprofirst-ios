// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes de la question de la mesure d'audience, au mot près ceux du site (`AccordMesure.svelte`,
/// `TelemetrieRGPD.svelte`, coprofirst 4.60.1) ; l'anglais est le sien. Ne rien reformuler sans accord.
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
    static var politique: String { Langue.texte("Voir la politique complète") }

    static func enregistree(_ accepte: Bool) -> String {
        accepte
            ? Langue.texte("Votre accord est enregistré.")
            : Langue.texte("Votre refus est enregistré, et vos données de navigation sont effacées.")
    }
}

/// La question et ses deux réponses (#858) : la même à l'ouverture et au Profil. « Oui » et « Non » ont la même
/// apparence, et rien n'est choisi d'avance : refuser doit être aussi simple qu'accepter (RGPD art. 7-3).
struct AccordMesureView: View {
    let installation: Installation
    /// La phrase à dire, une fois la réponse enregistrée.
    let repondu: (String) -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var envoi = false
    @State private var erreur: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(TextesMesure.question).accessibilityIdentifier("mesure.question")
            Text(TextesMesure.suites)
            VStack(spacing: 8) {
                reponse(true, TextesMesure.oui, "mesure.oui")
                reponse(false, TextesMesure.non, "mesure.non")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(TextesMesure.votreReponse)
            if let erreur { Text(erreur).font(.footnote).foregroundStyle(palette.danger) }
        }
        .foregroundStyle(palette.text)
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

/// La question posée à l'ouverture tant que le compte n'y a pas répondu. La fermer n'est pas répondre.
private struct QuestionMesure: ViewModifier {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var avis = AvisDuGeste()

    private var posee: Binding<Bool> {
        Binding(
            get: {
                parcours.consultation == nil && parcours.mesureFermee != installation.adresse
                    && parcours.ouverteAJour?.profil?.mesureADemander == true
            },
            set: { if !$0 { parcours.mesureFermee = installation.adresse } })
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: posee, onDismiss: avis.feuilleFermee) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            AccordMesureView(installation: installation) { avis.direApresFermeture($0) }
                            Link(
                                TextesMesure.politique,
                                destination: CheminDuSite.adresse(
                                    chemin: CheminDuSite.politiqueDeConfidentialite, sur: installation.adresse)
                            )
                            .font(.footnote)
                            .tint(palette.primary)
                        }
                        .padding(Mise.marge)
                        .largeurDeLecture()
                    }
                    .background(palette.bg)
                    .navigationTitle(TextesMesure.titre)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fermer") { parcours.mesureFermee = installation.adresse }
                                .accessibilityIdentifier("mesure.fermer")
                        }
                    }
                }
                .presentationDragIndicator(.visible)
            }
            .avisEphemere(avis)
    }
}

extension View {
    func questionMesure(_ installation: Installation) -> some View {
        modifier(QuestionMesure(installation: installation))
    }
}
