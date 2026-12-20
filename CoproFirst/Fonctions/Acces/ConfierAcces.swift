// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Confier un accès du lot à une personne extérieure, ou corriger sa fiche** (#720,
/// coprofirst#3777) — `ConfierBadge.svelte` et `ChampsPersonneExterieure.svelte` : sa fonction
/// et son nom, requis ; un téléphone et un courriel, s'il le faut. Le site ouvre le formulaire
/// sous la ligne du badge ; l'app, dans une feuille (divergence déclarée, `ux-patterns-ios`).
///
/// Offert seulement si le serveur le dit (`AccesDetenu.confiable`) ; le serveur reste le seul
/// juge, et un refus s'affiche en tête de la feuille, avec sa phrase.
struct ConfierAccesView: View {
    let acces: AccesDetenu
    let installation: Installation
    let service: any ServiceAcces
    /// Après un geste réussi : la phrase à dire, la liste se relit.
    let fait: (String) -> Void
    @State private var saisie: SaisiePersonneExterieure
    @State private var envoi = false
    @State private var erreur: String?
    @FocusState private var champ: Champ?
    @Environment(\.dismiss) private var fermer

    private enum Champ: Hashable { case fonction, nom, telephone, courriel }

    init(
        acces: AccesDetenu, installation: Installation, service: any ServiceAcces, fait: @escaping (String) -> Void
    ) {
        self.acces = acces
        self.installation = installation
        self.service = service
        self.fait = fait
        _saisie = State(initialValue: SaisiePersonneExterieure(acces.personneExterieure))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesPersonneExterieure.titre, erreur: erreur) {
            Section {
                LabeledContent(LibellesAcces.typeAcces(acces.type)) {
                    Text(acces.code).font(.body.monospaced())
                }
            }
            Section {
                TextField(TextesPersonneExterieure.fonctionIndication, text: $saisie.fonction)
                    .textInputAutocapitalization(.sentences)
                    .focused($champ, equals: .fonction)
                    .submitLabel(.next)
                    .onSubmit { champ = .nom }
                    .accessibilityIdentifier("acces.personne.fonction")
            } header: {
                Text(TextesPersonneExterieure.fonction)
            }
            Section(TextesPersonneExterieure.nom) {
                TextField(TextesPersonneExterieure.nom, text: $saisie.nom)
                    .textContentType(.name)
                    .autocorrectionDisabled()
                    .focused($champ, equals: .nom)
                    .submitLabel(.next)
                    .onSubmit { champ = .telephone }
                    .accessibilityIdentifier("acces.personne.nom")
            }
            Section {
                TextField(TextesPersonneExterieure.telephone, text: $saisie.telephone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .focused($champ, equals: .telephone)
                    .accessibilityIdentifier("acces.personne.telephone")
                TextField(TextesPersonneExterieure.courriel, text: $saisie.courriel)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($champ, equals: .courriel)
                    .submitLabel(.done)
                    .accessibilityIdentifier("acces.personne.courriel")
            } footer: {
                Text(TextesPersonneExterieure.aide)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !saisie.incomplete, identifiant: "acces.personne.enregistrer", envoyer: envoyer)
        }
        .disabled(envoi)
        .onAppear { champ = acces.personneExterieure == nil ? .fonction : nil }
    }

    private func envoyer() async {
        guard !saisie.incomplete else { return }
        envoi = true
        defer { envoi = false }
        do {
            try await service.confier(acces, a: saisie, dans: installation)
            fait(TextesPersonneExterieure.confie)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
