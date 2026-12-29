// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Ajouter une suite » (`SUITE` du site) : le Suivi d'abord — l'état courant choisi,
/// le garder fait de l'entrée un commentaire —, puis le commentaire, requis s'il est seul.
///
/// Et sa CORRECTION, « Modifier la suite » (#91) : la même feuille, partie d'une entrée
/// de l'Historique (`corrigee`). Le Suivi part de l'état qu'elle a donné — revenir à
/// celui d'avant en refait un commentaire — ; seul ce qui a changé part
/// (`CorrectionSuite`), et un texte mis en forme sur le site se montre sans se modifier.
struct SuiteFeuille: View {
    let affaire: DetailAffaire
    let installation: Installation
    /// L'entrée que la feuille corrige ; `nil` : elle en ajoute une.
    let corrigee: SuiteAffaire?
    let envoyee: (String) -> Void
    /// Une correction que l'affaire n'a pas suivie (#187) : ce que la réponse en dit,
    /// remis AVANT `envoyee`, à l'écran qui le présentera la feuille fermée.
    let nonSuivie: (IssueCorrection) -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var saisie: SaisieSuite
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var actif: Bool

    init(
        affaire: DetailAffaire, installation: Installation, corrigee: SuiteAffaire? = nil,
        envoyee: @escaping (String) -> Void, nonSuivie: @escaping (IssueCorrection) -> Void = { _ in }
    ) {
        self.affaire = affaire
        self.installation = installation
        self.corrigee = corrigee
        self.envoyee = envoyee
        self.nonSuivie = nonSuivie
        _saisie = State(
            initialValue: corrigee.map { SaisieSuite(corrigeant: $0, de: affaire) }
                ?? SaisieSuite(
                    affaire: affaire, pause: .offerte(pour: affaire, dans: installation),
                    fin: .offerte(pour: affaire, dans: installation)))
    }

    var body: some View {
        // En correction, le Suivi ne se montre que si la liste sait dire les deux états de l'entrée.
        let proposes = SaisieSuite.etats(pour: affaire)
        let etats =
            corrigee == nil
            ? SaisieSuite.choix(pour: affaire)
            : saisie.suiviCorrigeable(parmi: proposes.map(\.code)) ? proposes : []
        // Le mot court du site (`SUITE.court`) : le libellé entier se tronquait entre les boutons.
        FeuilleDeSaisie(titre: corrigee == nil ? Langue.texte("Suite") : TextesSuite.titreCorrection, erreur: erreur) {
            if !etats.isEmpty {
                Section {
                    Picker("État", selection: $saisie.statut) {
                        ForEach(etats, id: \.code) { etat in
                            Text(etat.libelle).tag(etat.code)
                        }
                    }
                    .accessibilityIdentifier("suite.etat")
                    if saisie.finMontree, let fin = saisie.fin { dateDeFin(fin) }
                } header: {
                    Text("Suivi")
                } footer: {
                    Text(piedDuSuivi)
                }
            }
            if saisie.pauseMontree(affaire.referentiels) { standBy }
            commentaire
        } barre: {
            BoutonsFeuille(envoi: envoi, actif: prete, identifiant: "suite.enregistrer", envoyer: envoyer)
        }
        .onAppear { actif = etats.isEmpty }
        // Une correction commencée ne se perd pas d'un glissement.
        .interactiveDismissDisabled(corrigee.map { !saisie.correction(depuis: $0, de: affaire).vide } ?? false)
    }

    private var prete: Bool {
        corrigee.map { saisie.prete(depuis: $0, de: affaire) } ?? saisie.prete
    }

    private var piedDuSuivi: String {
        if corrigee != nil { return saisie.changeEtat ? TextesSuite.etatDonne : TextesSuite.etatDAvant }
        return saisie.changeEtat
            ? Langue.texte("Le dossier changera d'état.") : Langue.texte("Garder l'état : un commentaire seul.")
    }

    /// « Date de fin », sous l'état qui clôt un dossier à confirmer (`DateDeFin` du site) : au jour de Paris.
    private func dateDeFin(_ fin: FinDeSuite) -> some View {
        DatePicker(
            FinDeSuite.libelle,
            selection: Binding(get: { saisie.fin?.jour ?? fin.jour }, set: { saisie.fin?.jour = $0 }),
            in: fin.bornes, displayedComponents: .date
        )
        .environment(\.timeZone, FormatsDuSite.paris)
        .accessibilityIdentifier("suite.fin")
    }

    /// « En stand-by », et sa date de reprise dès qu'elle est cochée (`CaseStandBy` du site) : à partir de
    /// demain, au jour de Paris, celui que le serveur juge.
    private var standBy: some View {
        Section {
            Toggle(
                TextesStandBy.enPause,
                isOn: Binding(get: { saisie.pause?.cochee ?? false }, set: { saisie.pause?.cochee = $0 })
                    .animation(.snappy)
            )
            .accessibilityIdentifier("suite.standby")
            if saisie.pause?.cochee == true {
                DatePicker(
                    TextesStandBy.reprise,
                    selection: Binding(
                        get: { saisie.pause?.reprise ?? PauseDeSuite.premierJour() },
                        set: { saisie.pause?.reprise = $0 }),
                    in: PauseDeSuite.premierJour()..., displayedComponents: .date
                )
                .environment(\.timeZone, FormatsDuSite.paris)
                .accessibilityIdentifier("suite.standby.reprise")
            }
        }
    }

    /// Le texte de l'entrée. Celui qu'on corrige et que l'app ne sait pas réécrire sans
    /// perte (gras, liste, lien) se montre tel quel, comme la description d'une affaire.
    @ViewBuilder private var commentaire: some View {
        if let fige = corrigee?.contenu, corrigee?.contenuSaisi == nil {
            Section {
                Text(TexteDuSite.riche(fige))
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("suite.texteFige")
            } header: {
                Text("Commentaire")
            } footer: {
                Text(TexteDuSite.miseEnFormeAuSite)
            }
        } else {
            Section("Commentaire") {
                TextField(
                    // Une correction n'a pas de pause : son texte suit l'état seul.
                    saisie.texteRequis
                        ? Langue.texte("Ajoutez un commentaire de suivi…")
                        : Langue.texte("Un mot sur ce changement (facultatif)"),
                    text: $saisie.contenu, axis: .vertical
                )
                .lineLimit(4...12)
                .focused($actif)
                .accessibilityIdentifier("suite.texte")
            }
        }
    }

    private func envoyer() async {
        guard let service = parcours.service.gestesAffaire else {
            erreur = AvisDuGeste.indisponible
            return
        }
        envoi = true
        defer { envoi = false }
        do {
            // Les mots de l'avis du site (`affaires-en-liste.ts`).
            if let corrigee {
                let correction = saisie.correction(depuis: corrigee, de: affaire)
                let issue = try await service.corrigerSuite(
                    correction, corrigee.id, de: affaire.id, dans: installation)
                if let issue { nonSuivie(issue) }
                envoyee(TextesSuite.corrigee)
            } else {
                try await service.ajouterSuite(saisie, a: affaire.id, dans: installation)
                envoyee(saisie.changeEtat ? TextesSuite.statutMisAJour : Langue.texte("Commentaire ajouté"))
            }
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
