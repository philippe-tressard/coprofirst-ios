// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les mots de l'encart de reclassement : ceux du site (`PropositionReclassement.svelte`,
/// coprofirst#3733, #717), traduits par sa table (`catalogueAnglais`, tables 1.37.0).
enum TextesReclassement {
    static func proposition(_ categorie: String, dans langue: Langue? = nil) -> String {
        Langue.texte(
            """
            L’éditeur propose de reclasser ce dossier en « \(categorie) » : il ne semble pas concerner le site, \
            mais la copropriété.
            """, dans: langue)
    }

    /// « Reclassé, il sera lu par : **Copropriétaires et locataires**. » — UNE phrase, qui
    /// lira en gras par sa variable (`PhraseBalisee` du site, #624).
    static func luPar(_ qui: String, dans langue: Langue? = nil) -> AttributedString {
        var phrase = AttributedString(Langue.texte("Reclassé, il sera lu par : \(qui).", dans: langue))
        if let valeur = phrase.range(of: qui) { phrase[valeur].inlinePresentationIntent = .stronglyEmphasized }
        return phrase
    }

    static func garderPrive(dans langue: Langue? = nil) -> String { Langue.texte("Garder privé", dans: langue) }

    static func reclasserEn(_ categorie: String, dans langue: Langue? = nil) -> String {
        Langue.texte("Reclasser en « \(categorie) »", dans: langue)
    }

    static func titre(_ decision: DecisionReclassement, dans langue: Langue? = nil) -> String {
        switch decision {
        case .reclasser: Langue.texte("Reclasser ce dossier", dans: langue)
        case .garder: Langue.texte("Garder ce dossier privé", dans: langue)
        }
    }

    static func message(
        _ decision: DecisionReclassement, _ proposition: PropositionReclassement, dans langue: Langue? = nil
    ) -> String {
        switch decision {
        case .reclasser:
            let (categorie, qui) = (proposition.libelle, proposition.lecture.titre)
            return Langue.texte(
                """
                Il passera en « \(categorie) » et sera lu comme les autres dossiers de cette catégorie, \
                avec tout son fil : \(qui).
                """, dans: langue)
        case .garder:
            return Langue.texte(
                """
                Il restera lu du seul gestionnaire du site, et il sera clos. Pour une demande à la copropriété, \
                vous ouvrirez un nouveau dossier.
                """, dans: langue)
        }
    }

    static func confirmer(_ decision: DecisionReclassement, dans langue: Langue? = nil) -> String {
        switch decision {
        case .reclasser: Langue.texte("Reclasser", dans: langue)
        case .garder: garderPrive(dans: langue)
        }
    }
}

/// Ce que l'auteur décide : chaque bouton de l'encart passe par sa confirmation.
enum DecisionReclassement: Identifiable {
    case reclasser, garder

    var id: Self { self }
    /// Le corps envoyé (`DecisionReclassement.accepter` du contrat).
    var accepter: Bool { self == .reclasser }
}

/// La proposition de reclassement d'un dossier Bug, à son auteur (#717) : l'encart
/// d'avertissement du site, sous la carte et au-dessus du fil — la phrase, qui lira le dossier
/// reclassé, puis « Garder privé » et « Reclasser en « … » », chacun confirmé par une alerte
/// (`confirmer` du site : la phrase dit ce qui change, elle se lit). Décidé, la fiche se
/// relit entière — le dossier que la route a changé, son fil — et l'encart s'en va.
///
/// Un échec se dit dans l'encart, sous ses phrases (`traiter` des files, #348) : l'avis du
/// site passerait au bas de l'écran, loin du geste, et l'encart reste à refaire.
struct EncartReclassement: View {
    let affaire: Int
    let proposition: PropositionReclassement
    let installation: Installation
    let recharger: () -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var demande: DecisionReclassement?
    @State private var envoi = false
    @State private var decide = false
    @State private var echec: String?

    var body: some View {
        if !decide {
            VStack(alignment: .leading, spacing: 10) {
                // La teinte de l'avertissement aux phrases seules : les boutons gardent leurs couleurs.
                Group {
                    Text(TextesReclassement.proposition(proposition.libelle))
                    Text(TextesReclassement.luPar(proposition.lecture.titre))
                        .accessibilityIdentifier("reclassement.lecture")
                }
                .foregroundStyle(palette.warningTexte)
                if let echec {
                    Label(echec, systemImage: "exclamationmark.circle")
                        .foregroundStyle(palette.danger)
                        .elementIdentifie("reclassement.echec", lu: echec)
                }
                // Côte à côte, à droite, comme le site ; l'un sous l'autre, pleine largeur, quand
                // le texte grandit ou que la catégorie est longue.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        boutons(pleineLargeur: false)
                    }
                    VStack(spacing: 8) { boutons(pleineLargeur: true) }
                }
            }
            .font(.subheadline)
            .encartAvertissement()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("reclassement.encart")
            .alert(
                demande.map { TextesReclassement.titre($0) } ?? "",
                isPresented: Binding(get: { demande != nil }, set: { if !$0 { demande = nil } }),
                presenting: demande
            ) { decision in
                Button("Annuler", role: .cancel) {}
                Button(TextesReclassement.confirmer(decision)) { Task { await decider(decision) } }
                    .accessibilityIdentifier("reclassement.confirmer")
            } message: { decision in
                Text(TextesReclassement.message(decision, proposition))
            }
        }
    }

    @ViewBuilder
    private func boutons(pleineLargeur: Bool) -> some View {
        Button { demande = .garder } label: {
            Text(TextesReclassement.garderPrive()).frame(maxWidth: pleineLargeur ? .infinity : nil)
        }
        .buttonStyle(.bordered)
        .tint(palette.primary)
        .disabled(envoi)
        .gesteEnLigne()
        .accessibilityIdentifier("reclassement.garder")
        Button { demande = .reclasser } label: {
            Text(TextesReclassement.reclasserEn(proposition.libelle)).frame(maxWidth: pleineLargeur ? .infinity : nil)
        }
        .buttonStyle(.borderedProminent)
        .tint(palette.primaryPlein)
        .disabled(envoi)
        .gesteEnLigne()
        .accessibilityIdentifier("reclassement.reclasser")
    }

    private func decider(_ decision: DecisionReclassement) async {
        guard let service = parcours.service.gestesAffaire else {
            echec = AvisDuGeste.indisponible
            return
        }
        envoi = true
        defer { envoi = false }
        do {
            try await service.deciderReclassement(accepter: decision.accepter, de: affaire, dans: installation)
            withAnimation(.snappy) { decide = true }
            recharger()
        } catch {
            withAnimation(.snappy) { echec = ErreurService.depuis(error).phrase }
        }
    }
}
