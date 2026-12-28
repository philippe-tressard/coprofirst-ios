// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Donner un rôle « sous preuve » (`gestes_roles.sous_preuve`, #859) : la question de la
/// confirmation (`QuestionRole.svelte`) et le mot de passe de la personne qui agit. Un refus
/// se montre ici, avec la phrase du serveur : un mot de passe mal tapé se reprend.
///
/// Le mot de passe ne vit que dans l'état de cette feuille.
struct RoleSousPreuveFeuille: View {
    let confirmation: ConfirmationRole
    let donner: (String) async -> String?
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @State private var motDePasse = ""
    @State private var envoi = false
    @State private var refus: String?

    var body: some View {
        FeuilleDeSaisie(titre: TextesUtilisateursAdmin.confirmer, erreur: refus) {
            Section {
                Text(confirmation.question).font(.headline)
                ForEach([confirmation.suite, confirmation.prevenus].compactMap { $0 }, id: \.self) { phrase in
                    Text(phrase).font(.subheadline).foregroundStyle(palette.textMuted)
                }
            }
            Section {
                SecureField(TextesUtilisateursAdmin.votreMotDePasse, text: $motDePasse)
                    .textContentType(.password)
                    .accessibilityIdentifier("admin.role.motDePasse")
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesUtilisateursAdmin.confirmer, actif: !motDePasse.isEmpty,
                identifiant: "admin.role.confirmer"
            ) {
                envoi = true
                defer { envoi = false }
                refus = await donner(motDePasse)
                if refus == nil { fermer() }
            }
        }
        .interactiveDismissDisabled(envoi)
    }
}
