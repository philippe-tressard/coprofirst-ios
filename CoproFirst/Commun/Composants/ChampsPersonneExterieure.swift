// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les champs d'une personne extérieure (`ChampsPersonneExterieure.svelte`), écrits une fois pour
/// le badge qu'on lui confie (#720) et pour la clé ou le matériel (#910) : sa fonction et son nom,
/// requis ; un téléphone et un courriel, s'il le faut. Trois sections d'un formulaire ; l'`aide`
/// dit qui la lira et quand elle s'efface — ce n'est pas la même règle d'un écran à l'autre.
struct ChampsPersonneExterieure: View {
    @Binding var saisie: SaisiePersonneExterieure
    /// Le préfixe des identifiants d'accessibilité (`acces.personne`).
    let identifiant: String
    let aide: String
    /// Le clavier s'ouvre sur la fonction : une fiche neuve.
    var focusAuDepart = false
    @FocusState private var champ: Champ?
    /// Le focus de départ ne se pose qu'UNE fois : la rangée d'un formulaire réapparaît à chaque
    /// défilement, et le clavier reviendrait sur la fonction.
    @State private var focusPose = false

    private enum Champ: Hashable { case fonction, nom, telephone, courriel }

    var body: some View {
        Section {
            TextField(TextesPersonneExterieure.fonctionIndication, text: $saisie.fonction)
                .textInputAutocapitalization(.sentences)
                .focused($champ, equals: .fonction)
                .submitLabel(.next)
                .onSubmit { champ = .nom }
                .accessibilityIdentifier("\(identifiant).fonction")
                .onAppear {
                    guard focusAuDepart, !focusPose else { return }
                    focusPose = true
                    champ = .fonction
                }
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
                .accessibilityIdentifier("\(identifiant).nom")
        }
        Section {
            TextField(TextesPersonneExterieure.telephone, text: $saisie.telephone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .focused($champ, equals: .telephone)
                .accessibilityIdentifier("\(identifiant).telephone")
            TextField(TextesPersonneExterieure.courriel, text: $saisie.courriel)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($champ, equals: .courriel)
                .submitLabel(.done)
                .accessibilityIdentifier("\(identifiant).courriel")
        } footer: {
            Text(aide)
        }
    }
}
