// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Donner un rôle « sous preuve » (`gestes_roles.sous_preuve`, #859) : la question de la
/// confirmation (`QuestionRole.svelte`) et le mot de passe de la personne qui agit. Un refus
/// se montre ici, avec la phrase du serveur : un mot de passe mal tapé se reprend.
///
/// Le mot de passe ne vit que dans l'état de cette feuille. Qui n'en a pas (un compte créé par Google ou
/// Apple) reçoit d'ici le lien qui en fait choisir un, comme au site (`MotDePasseActuel.svelte`, #868).
struct RoleSousPreuveFeuille: View {
    let confirmation: ConfirmationRole
    let installation: Installation
    let donner: (String) async -> String?
    @Environment(Parcours.self) private var parcours
    @Environment(\.dismiss) private var fermer
    @Environment(\.palette) private var palette
    @State private var motDePasse = ""
    @State private var envoi = false
    @State private var refus: String?
    @State private var lienParti = false

    private var courrielSansMotDePasse: String? {
        parcours.ouverteAJour?.profil?.courrielSansMotDePasse
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesUtilisateursAdmin.confirmer, erreur: refus) {
            Section {
                Text(confirmation.question).font(.headline)
                ForEach([confirmation.suite, confirmation.prevenus].compactMap { $0 }, id: \.self) { phrase in
                    Text(phrase).font(.subheadline).foregroundStyle(palette.textMuted)
                }
            }
            Section {
                if let courriel = courrielSansMotDePasse {
                    lien(courriel)
                } else {
                    SecureField(TextesUtilisateursAdmin.votreMotDePasse, text: $motDePasse)
                        .textContentType(.password)
                        .accessibilityIdentifier("admin.role.motDePasse")
                }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesUtilisateursAdmin.confirmer,
                actif: !motDePasse.isEmpty && courrielSansMotDePasse == nil,
                identifiant: "admin.role.confirmer"
            ) {
                envoi = true
                defer { envoi = false }
                refus = await donner(motDePasse)
                if refus == nil { fermer() }
            }
        }
        .interactiveDismissDisabled(envoi)
        // Le compte se relit : un mot de passe choisi depuis rend le champ.
        .task { await parcours.rafraichirProfil() }
    }

    @ViewBuilder private func lien(_ courriel: String) -> some View {
        if lienParti {
            Text(TextesUtilisateursAdmin.lienParti(courriel))
                .accessibilityIdentifier("admin.role.lienParti")
        } else {
            Text(TextesUtilisateursAdmin.sansMotDePasse)
            Button(TextesUtilisateursAdmin.recevoirLeLien) { Task { await demanderLeLien(courriel) } }
                .disabled(envoi)
                .gesteEnLigne()
                .accessibilityIdentifier("admin.role.recevoirLeLien")
        }
    }

    private func demanderLeLien(_ courriel: String) async {
        guard let service = parcours.service as? any ServiceUtilisateursAdmin else { return }
        envoi = true
        defer { envoi = false }
        do {
            try await service.envoyerLienDeMotDePasse(a: courriel, dans: installation)
            refus = nil
            lienParti = true
        } catch {
            refus = ErreurService.depuis(error).phrase
        }
    }
}
