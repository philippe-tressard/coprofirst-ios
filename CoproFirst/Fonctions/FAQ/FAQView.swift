// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes de l'écran, écrits une fois — ceux du site (`faq/+page.svelte`).
enum TextesFAQ {
    static var vide: String { Langue.texte("Aucune question pour l'instant") }
    static var pasTrouve: String { Langue.texte("Vous ne trouvez pas la réponse ?") }
    static var pasTrouveTexte: String {
        Langue.texte(
            """
            Créez une affaire via la rubrique Affaires et le conseil syndical vous répondra dans les \
            meilleurs délais.
            """)
    }
    static var nouvelleAffaire: String { Langue.texte("Créer une affaire") }
    static var manuel: String {
        Langue.texte("Le Manuel utilisateur vous guide pas à pas.")
    }
    static var ouvrirManuel: String { Langue.texte("Ouvrir le Manuel utilisateur") }
    static var copierLien: String { Langue.texte("Copier le lien") }
    /// Divergence déclarée : la rédaction reste au site — dit à qui le serveur l'ouvre.
    static var redactionAuSite: String {
        Langue.texte("Rédiger, masquer ou réorganiser les questions se fait sur le site.")
    }
    static var ouvrirSite: String { Langue.texte("Ouvrir la FAQ sur le site") }
}

/// La FAQ de la résidence : une section par catégorie, une question dépliée à la
/// fois, la réponse en texte riche. Lecture seule ; qui peut la rédiger (`peut_rediger`,
/// servi par GET /faq/gestes) le fait sur le site, et l'écran le lui dit.
struct FAQView: View {
    let installation: Installation
    var titre = "FAQ"
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette

    var body: some View {
        let service = parcours.serviceFAQ
        let installation = installation
        Chargement(
            charger: {
                async let questions = service.questionsFAQ(installation)
                // Le droit de rédiger est SERVI (#87). Illisible, il vaut « non » : la FAQ
                // se lit quand même, sans l'indication réservée à qui la rédige.
                async let redige = try? service.peutRedigerLaFAQ(installation)
                return FAQLue(
                    categories: CategorieFAQ.regrouper(try await questions), peutRediger: await redige ?? false)
            },
            contenu: { lue, recharger in ListeFAQ(lue: lue, installation: installation, recharger: recharger) },
            squelette: {
                ListeFAQ(lue: FAQLue(categories: Self.squelette), installation: installation, recharger: {})
            }
        )
        .background(palette.bg)
        .navigationTitle(titre)
        .titreDeMenu()
        .toolbar { PastilleOuSuisJe(installation: installation, cloche: true) }
    }

    private static let squelette = [
        CategorieFAQ(
            nom: "Une catégorie",  // langue : squelette masqué (redacted), jamais lu
            questions: (1...4).map {
                QuestionFAQ(
                    id: $0, categorie: "",
                    question: "Une question fréquente de la résidence",  // langue : squelette masqué (redacted)
                    reponse: "")
            }),
    ]
}

private struct ListeFAQ: View {
    let lue: FAQLue
    let installation: Installation
    let recharger: () -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var ouverte: Int?

    var body: some View {
        List {
            if lue.categories.isEmpty {
                ContentUnavailableView(TextesFAQ.vide, systemImage: "questionmark.bubble")
                    .listRowBackground(Color.clear)
            }
            ForEach(lue.categories) { categorie in
                Section {
                    ForEach(categorie.questions) { question in
                        LigneQuestion(question: question, installation: installation, ouverte: $ouverte)
                            .listRowBackground(palette.surface)
                    }
                } header: {
                    Text(categorie.nom).styleLibelle()
                }
            }
            sectionAide
        }
        .scrollContentBackground(.hidden)
        .largeurDeLecture()
        .actualisable { recharger() }
        .sensoryFeedback(.selection, trigger: ouverte)
    }

    /// L'encart du bas de la page du site, puis la rédaction réservée au site.
    private var sectionAide: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesFAQ.pasTrouve).font(.headline).foregroundStyle(palette.text)
                Text(TextesFAQ.pasTrouveTexte).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            .padding(.vertical, 4)
            .listRowBackground(palette.surface)
            if let affaires = ongletAffaires {
                Button {
                    parcours.onglet = affaires
                } label: {
                    Label(TextesFAQ.nouvelleAffaire, systemImage: "exclamationmark.bubble")
                }
                .listRowBackground(palette.surface)
            }
            Link(destination: ManuelUtilisateur.adresse(de: installation)) {
                Label(TextesFAQ.ouvrirManuel, systemImage: "book")
            }
            .listRowBackground(palette.surface)
        } footer: {
            if lue.peutRediger {
                VStack(alignment: .leading, spacing: 6) {
                    Text(TextesFAQ.redactionAuSite)
                    Link(
                        TextesFAQ.ouvrirSite,
                        destination: CheminDuSite.adresse(page: CheminDuSite.pageFAQ, sur: installation.adresse))
                        .fontWeight(.semibold)
                }
                .font(.footnote)
                .padding(.top, 6)
            }
        }
    }

    /// L'onglet des affaires, s'il est dans la barre (au-delà de quatre, il vit sous « Plus »).
    private var ongletAffaires: String? {
        installation.pages.prefix(4).first { $0.id == "mes-demandes" }?.id
    }
}

/// Une question, dépliable ; une seule ouverte à la fois, comme sur le site.
private struct LigneQuestion: View {
    let question: QuestionFAQ
    let installation: Installation
    @Binding var ouverte: Int?
    @Environment(\.palette) private var palette

    var body: some View {
        DisclosureGroup(isExpanded: deplie) {
            Text(TexteDuSite.riche(question.reponse))
                .font(.body)
                .foregroundStyle(palette.text)
                .tint(palette.primary)
                .textSelection(.enabled)
                .padding(.vertical, 6)
        } label: {
            Text(question.question)
                .font(.body.weight(.medium))
                .foregroundStyle(palette.text)
                .padding(.vertical, 4)
        }
        .tint(palette.textMuted)
        .contextMenu {
            Button {
                UIPasteboard.general.url = lien
            } label: {
                Label(TextesFAQ.copierLien, systemImage: "link")
            }
            ShareLink(item: lien)
        }
        .accessibilityIdentifier("faq.\(question.id)")
    }

    /// Le lien du site vers cette question (`#faq-<id>`).
    private var lien: URL {
        let page = CheminDuSite.adresse(page: CheminDuSite.pageFAQ, sur: installation.adresse)
        var composants = URLComponents(url: page, resolvingAgainstBaseURL: false)
        composants?.fragment = "faq-\(question.id)"
        return composants?.url ?? installation.adresse
    }

    private var deplie: Binding<Bool> {
        Binding(
            get: { ouverte == question.id },
            set: { valeur in withAnimation(.snappy) { ouverte = valeur ? question.id : nil } })
    }
}

extension FAQView: EcranDeMenu {
    init(contexte: ContexteDeMenu) {
        self.init(installation: contexte.installation, titre: contexte.page.titre)
    }
}
