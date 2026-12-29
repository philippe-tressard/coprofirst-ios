// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La confirmation : ce qui sera effacé (servi), le mot de passe, un motif facultatif. L'effacement immédiat (#875)
/// propose en plus une raison servie, et son geste est un bouton plein sous la saisie : l'irréversible se lit en
/// entier, à côté de ce qu'il emporte, et non abrégé dans la barre.
struct DemandeSuppressionFeuille: View {
    let demander: (SaisieSuppression) async -> String?
    /// Figé à l'ouverture : ce que la personne a lu est ce qui part, même si l'écran dessous se relit.
    @State private var etat: EtatSuppressionCompte
    @State private var saisie: SaisieSuppression
    @State private var envoi = false
    @State private var refus: String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette

    init(etat: EtatSuppressionCompte, demander: @escaping (SaisieSuppression) async -> String?) {
        self.demander = demander
        _etat = State(initialValue: etat)
        _saisie = State(initialValue: SaisieSuppression(immediat: etat.immediat))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesSuppressionCompte.titre, erreur: nil) {
            Section {
                ForEach(Array(etat.consequences.enumerated()), id: \.offset) { _, consequence in
                    Text(consequence).font(.subheadline)
                }
            }
            Section {
                SecureField("Votre mot de passe, pour confirmer", text: $saisie.motDePasse)
                    .textContentType(.password)
                    .accessibilityIdentifier("suppression.motDePasse")
                if etat.immediat { choixDeLaRaison }
                TextField(
                    etat.immediat ? TextesSuppressionCompte.commentaire : TextesSuppressionCompte.motif,
                    text: $saisie.motif, axis: .vertical
                )
                .lineLimit(2...4)
                .borne($saisie.motif, a: LimitesSuppressionCompte.commentaire)
                .accessibilityIdentifier("suppression.motif")
            } footer: {
                if etat.immediat { Text(TextesSuppressionCompte.transmis) }
            }
            if let refus { MessageErreur(texte: refus) }
            if etat.immediat { supprimer }
        } barre: {
            if etat.immediat {
                ToolbarItem(placement: .cancellationAction) {
                    Button(TextesFeuille.annuler) { fermer() }
                        .disabled(envoi)
                        .accessibilityIdentifier("suppression.annuler")
                }
            } else {
                BoutonsFeuille(
                    envoi: envoi, libelle: Langue.texte("Confirmer la demande"), actif: !saisie.motDePasse.isEmpty,
                    identifiant: "suppression.confirmer", envoyer: envoyer)
            }
        }
        .interactiveDismissDisabled(envoi)
    }

    private var choixDeLaRaison: some View {
        Picker(TextesSuppressionCompte.raison, selection: $saisie.raison) {
            Text(TextesSuppressionCompte.nonPrecisee).tag(String?.none)
            ForEach(etat.raisons, id: \.code) { Text($0.libelle).tag(String?.some($0.code)) }
        }
        // Une page plutôt qu'un menu : au très grand texte, le menu coupait la valeur (« Non…écisée »).
        .pickerStyle(.navigationLink)
        .accessibilityIdentifier("suppression.raison")
    }

    private var supprimer: some View {
        Section {
            Button(role: .destructive) { Task { await envoyer() } } label: {
                HStack(spacing: 8) {
                    if envoi { ProgressView().tint(palette.surPlein) }
                    Text(TextesSuppressionCompte.confirmer).font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: Mise.cible)
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.dangerPlein)
            .disabled(saisie.motDePasse.isEmpty || envoi)
            .gesteEnLigne()
            .accessibilityIdentifier("suppression.confirmer")
            .listRowInsets(EdgeInsets())
        }
        .listRowBackground(Color.clear)
    }

    private func envoyer() async {
        guard !envoi else { return }
        envoi = true
        defer { envoi = false }
        refus = await demander(saisie)
        if refus == nil { fermer() }
    }
}
