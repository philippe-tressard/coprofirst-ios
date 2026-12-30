// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La feuille des questions sur l'arrivée ou l'achat (`ChampsArrivee.svelte`), au profil et au conseil. Aucune
/// n'est obligatoire, et une question ne paraît que si la réponse d'avant la rend utile.
struct FeuilleArrivee: View {
    let questions: QuestionsDArrivee
    let lue: ArriveeDeclaree
    /// Le conseil répond à la place de la personne : il pose aussi la question de la société, que la personne
    /// règle avec ses informations personnelles.
    let parLeConseil: Bool
    let envoyer: (SaisieArrivee.Envoyee) async throws -> Void
    @State private var saisie: SaisieArrivee
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    init(
        questions: QuestionsDArrivee, lue: ArriveeDeclaree, parLeConseil: Bool,
        envoyer: @escaping (SaisieArrivee.Envoyee) async throws -> Void
    ) {
        self.questions = questions
        self.lue = lue
        self.parLeConseil = parLeConseil
        self.envoyer = envoyer
        _saisie = State(initialValue: SaisieArrivee(lue))
    }

    var body: some View {
        FeuilleDeSaisie(titre: parLeConseil ? TextesArrivee.titreFiche : TextesArrivee.titre, erreur: erreur) {
            if questions.emmenage {
                question(
                    TextesArrivee.emmenage(parLeConseil: parLeConseil), $saisie.emmenage, "emmenage",
                    aide: parLeConseil ? nil : TextesArrivee.emmenageAide)
            }
            if questions.achat {
                question(TextesArrivee.achat(parLeConseil: parLeConseil), $saisie.achat, "achat")
            }
            if saisie.concerneUnBien(questions) { bien }
            if questions.achat, saisie.achat == true { achat }
            if questions.achat, parLeConseil { societe }
            if questions.emmenage, saisie.emmenage == true, !lue.interphoneInutile {
                Section {
                    champ(TextesArrivee.interphone, $saisie.interphone, LimitesArrivee.interphone, "interphone")
                } footer: {
                    Text(TextesArrivee.interphoneAide)
                }
            }
        } barre: {
            BoutonsFeuille(envoi: envoi, identifiant: "arrivee.enregistrer", envoyer: enregistrer)
        }
        .disabled(envoi)
        .interactiveDismissDisabled(envoi)
    }

    @ViewBuilder private var bien: some View {
        Section {
            ChampDateFacultative(
                libelle: questions.libelleDate, connue: $saisie.dateConnue, date: $saisie.date,
                identifiant: "arrivee.date")
        }
        Section(TextesArrivee.biens) {
            ForEach(NatureDuBien.allCases, id: \.self) { nature in
                let coche = saisie.biens[nature]?.coche == true
                LigneACocher(coche: coche, identifiant: "arrivee.bien.\(nature.rawValue)") {
                    withAnimation(.snappy) { saisie.biens[nature, default: .init()].coche.toggle() }
                } contenu: {
                    Text(TextesArrivee.nature(nature))
                }
                if coche {
                    champ(
                        TextesArrivee.numero, numero(nature), SaisieArrivee.Bien.caracteres,
                        "numero.\(nature.rawValue)", indication: TextesArrivee.numeroIndication)
                }
            }
        }
    }

    @ViewBuilder private var achat: some View {
        if !lue.ancienInutile {
            Section {
                champ(TextesArrivee.ancien, $saisie.ancien, LimitesArrivee.ancien, "ancien")
            } footer: {
                Text(TextesArrivee.ancienAide)
            }
        }
        question(TextesArrivee.aPlusieurs, $saisie.aPlusieurs, "plusieurs")
    }

    @ViewBuilder private var societe: some View {
        question(TextesArrivee.enSociete, $saisie.enSociete, "enSociete")
        if saisie.enSociete == true {
            Section {
                champ(TextesArrivee.nomSociete, $saisie.societe, LimitesArrivee.societe, "societe")
            }
        }
    }

    private func question(
        _ libelle: String, _ reponse: Binding<Bool?>, _ nom: String, aide: String? = nil
    ) -> some View {
        Section {
            QuestionOuiNon(libelle: libelle, reponse: reponse, identifiant: "arrivee.\(nom)")
        } footer: {
            if let aide { Text(aide) }
        }
    }

    /// Le libellé reste au-dessus de la saisie : une indication seule disparaît à la première lettre.
    private func champ(
        _ libelle: String, _ texte: Binding<String>, _ limite: Int, _ nom: String, indication: String = ""
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(libelle).font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(indication, text: texte)
                .borne(texte, a: limite)
                .accessibilityLabel(libelle)
                .accessibilityIdentifier("arrivee.\(nom)")
        }
    }

    private func numero(_ nature: NatureDuBien) -> Binding<String> {
        Binding(get: { saisie.biens[nature]?.numero ?? "" }, set: { saisie.biens[nature]?.numero = $0 })
    }

    private func enregistrer() async {
        envoi = true
        defer { envoi = false }
        do {
            try await envoyer(saisie.envoyee(questions, avecSociete: parLeConseil))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Une question à deux réponses, sans réponse d'avance : ni oui ni non tant qu'on n'a rien touché — ce qu'un
/// interrupteur ne sait pas dire.
struct QuestionOuiNon: View {
    let libelle: String
    @Binding var reponse: Bool?
    let identifiant: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(libelle).accessibilityHidden(true)
            HStack(spacing: 8) {
                ForEach([true, false], id: \.self) { oui in
                    Pastille(libelle: TextesFiches.ouiNon(oui), retenue: reponse == oui) {
                        withAnimation(.snappy) { reponse = oui }
                    }
                    .accessibilityIdentifier("\(identifiant).\(oui ? "oui" : "non")")
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(libelle)
        .sensoryFeedback(.selection, trigger: reponse)
    }
}
