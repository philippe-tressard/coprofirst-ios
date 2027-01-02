// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import SwiftUI

/// Ce qui identifie l'objet : son code, son type — à l'enregistrement seul —, son état.
struct SectionsDeLObjet: View {
    @Binding var saisie: SaisieAcces

    var body: some View {
        Section {
            ChampDeReference(
                titre: TextesSaisieAcces.code, exemple: TextesSaisieAcces.codeExemple, texte: $saisie.code,
                limite: LimitesAcces.codeMax, identifiant: "cs.acces.code")
        } header: {
            Text(TextesSaisieAcces.code)
        } footer: {
            Text(TextesSaisieAcces.codeAide)
        }
        if saisie.nouvel {
            Section(TextesSaisieAcces.type) {
                FlowCapsules {
                    ForEach(TypeAcces.allCases) { type in
                        Pastille(libelle: type.libelle, retenue: saisie.type == type) {
                            withAnimation(.snappy(duration: 0.2)) { saisie.changer(type: type) }
                        }
                        .accessibilityIdentifier("cs.acces.type.\(type.rawValue)")
                    }
                }
                .sensoryFeedback(.selection, trigger: saisie.type)
            }
        }
        Section {
            FlowCapsules {
                ForEach(Components.Schemas.StatutAcces.Connue.allCases, id: \.self) { statut in
                    let code = statut.rawValue
                    Pastille(libelle: LibellesAcces.statutAcces(code).libelle, retenue: saisie.statut == code) {
                        saisie.statut = code
                    }
                    .accessibilityIdentifier("cs.acces.etat.\(code)")
                }
            }
            .sensoryFeedback(.selection, trigger: saisie.statut)
        } header: {
            Text(TextesSaisieAcces.etat)
        } footer: {
            Text(TextesSaisieAcces.etatAide)
        }
    }
}

/// Ce qu'il ouvre : une rangée plate de lieux, ceux que le serveur permet à ce type. Ce que les lots du porteur
/// justifient se PROPOSE ; rien ne se coche seul.
struct SectionPortes: View {
    @Binding var saisie: SaisieAcces
    let propositions: PropositionsAcces
    let proposees: [PorteProposee]
    @Environment(\.palette) private var palette

    private var suitLeLot: Bool { propositions.suitLeLot(saisie.type) }
    private var reprises: Bool { proposees.allSatisfy { saisie.portes.contains($0.code) } }

    var body: some View {
        SectionPliee(
            titre: TextesPortes.titre, resume: TextesPortes.resume(saisie, suitLeLot: suitLeLot),
            identifiant: "cs.acces.portes", ouverte: !saisie.portes.isEmpty || saisie.exceptionCS
        ) {
            FlowCapsules {
                ForEach(propositions.portes(saisie.type, ouvertes: saisie.portes)) { porte in
                    Pastille(libelle: porte.libelle, retenue: saisie.portes.contains(porte.code)) {
                        withAnimation(.snappy(duration: 0.2)) { saisie.basculer(porte.code, propositions.arbre) }
                    }
                    .accessibilityIdentifier("cs.acces.porte.\(porte.code)")
                }
            }
            .sensoryFeedback(.selection, trigger: saisie.portes)
            if !proposees.isEmpty { proposition }
            AideDeChamp(TextesPortes.aide(saisie, suitLeLot: suitLeLot))
            Toggle(TextesPortes.exception, isOn: $saisie.exceptionCS)
                .accessibilityIdentifier("cs.acces.exception")
            AideDeChamp(TextesPortes.exceptionAide)
        }
    }

    private var proposition: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(TextesPortes.justifiees).font(.subheadline.weight(.semibold)).foregroundStyle(palette.text)
            ForEach(proposees) { porte in
                Text(verbatim: propositions.nom(porte.code) + Separateur.tiret + porte.raison)
                    .font(.footnote).foregroundStyle(palette.textMuted)
            }
            Button(reprises ? TextesPortes.reprise : TextesPortes.reprendre) {
                withAnimation(.snappy(duration: 0.2)) { saisie.portes.formUnion(proposees.map(\.code)) }
            }
            .buttonStyle(.bordered)
            .tint(palette.primary)
            .disabled(reprises)
            .accessibilityIdentifier("cs.acces.reprendre")
        }
        .padding(.vertical, 4)
    }
}

/// Deux textes, deux lecteurs : la note pour l'occupant, et le commentaire que le conseil garde pour lui.
struct SectionTextesAcces: View {
    @Binding var saisie: SaisieAcces

    var body: some View {
        let rempli = [saisie.noteOccupant, saisie.commentaire].contains { $0.nulSiVide != nil }
        SectionPliee(
            titre: TextesBadgesCS.commentaire, resume: rempli ? TextesSaisieAcces.renseigne : TextesSaisieAcces.aucun,
            identifiant: "cs.acces.textes", ouverte: rempli
        ) {
            ChampDeTexte(
                titre: TextesSaisieAcces.note, exemple: TextesSaisieAcces.noteExemple, aide: TextesSaisieAcces.noteAide,
                texte: $saisie.noteOccupant, limite: LimitesAcces.noteMax, identifiant: "cs.acces.note")
            ChampDeTexte(
                titre: TextesSaisieAcces.commentaire, exemple: TextesSaisieAcces.commentaireExemple,
                aide: TextesSaisieAcces.commentaireAide, texte: $saisie.commentaire,
                limite: LimitesAcces.commentaireMax, identifiant: "cs.acces.commentaire")
        }
    }
}

/// Un texte de plusieurs lignes, son titre dessus et qui le lira dessous.
private struct ChampDeTexte: View {
    let titre: String
    let exemple: String
    let aide: String
    @Binding var texte: String
    let limite: Int
    let identifiant: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titre).styleLibelle().accessibilityHidden(true)
            TextField(titre, text: $texte, prompt: Text(verbatim: exemple), axis: .vertical)
                .lineLimit(2...6)
                .borne($texte, a: limite)
                .accessibilityIdentifier(identifiant)
            AideDeChamp(aide)
        }
        .padding(.vertical, 4)
    }
}

/// Le dossier dont le geste relève, par son numéro.
struct SectionDossier: View {
    @Binding var saisie: SaisieAcces

    var body: some View {
        SectionPliee(
            titre: TextesSaisieAcces.dossier, resume: saisie.dossier.nulSiVide ?? TextesSaisieAcces.aucun,
            identifiant: "cs.acces.dossiers", ouverte: false
        ) {
            ChampDeReference(
                titre: TextesSaisieAcces.dossier, exemple: TextesSaisieAcces.dossierExemple, texte: $saisie.dossier,
                limite: LimitesAcces.dossierMax, identifiant: "cs.acces.dossier")
            AideDeChamp(TextesSaisieAcces.dossierAide)
        }
    }
}

/// Une référence telle qu'elle se lit sur l'objet ou sur le dossier : en capitales, jamais corrigée.
private struct ChampDeReference: View {
    let titre: String
    let exemple: String
    @Binding var texte: String
    let limite: Int
    let identifiant: String

    var body: some View {
        TextField(titre, text: $texte, prompt: Text(verbatim: exemple))
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .borne($texte, a: limite)
            .accessibilityIdentifier(identifiant)
    }
}

/// L'aide d'un champ dans une section repliée, où le pied de section se lirait même repliée.
private struct AideDeChamp: View {
    let texte: String
    @Environment(\.palette) private var palette

    init(_ texte: String) { self.texte = texte }

    var body: some View {
        Text(verbatim: texte)
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Une section facultative : repliée, son résumé dit ce qu'elle porte ; ouverte d'office quand elle est remplie.
private struct SectionPliee<Contenu: View>: View {
    let titre: String
    let resume: String
    let identifiant: String
    @ViewBuilder let contenu: () -> Contenu
    @State private var ouverte: Bool
    @Environment(\.palette) private var palette

    init(
        titre: String, resume: String, identifiant: String, ouverte: Bool, @ViewBuilder contenu: @escaping () -> Contenu
    ) {
        self.titre = titre
        self.resume = resume
        self.identifiant = identifiant
        self.contenu = contenu
        _ouverte = State(initialValue: ouverte)
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $ouverte.animation(.snappy), content: contenu) {
                // L'identifiant sur l'intitulé seul : posé sur le groupe, il couvrirait ses lignes.
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: titre).fontWeight(.semibold).foregroundStyle(palette.text)
                    Text(verbatim: resume).font(.footnote).foregroundStyle(palette.textMuted)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(identifiant)
            }
        }
    }
}
