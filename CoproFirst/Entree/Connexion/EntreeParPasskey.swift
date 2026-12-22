// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Se connecter avec une passkey », sous « Se connecter », comme sur le site (#725) :
/// aucune adresse à saisir, l'appareil propose les passkeys qu'il garde pour la résidence.
/// Offert seulement là où l'app peut en présenter une (`ServiceCoproFirst.passkeysOffertes`).
struct EntreeParPasskey: View {
    let installation: Installation
    /// Un autre geste court (le mot de passe part) : le bouton attend.
    let occupe: Bool
    /// Ce qui suit une session ouverte — le même chemin que le mot de passe ; l'adresse du compte.
    let entrer: (String?) async -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(Reseau.self) private var reseau
    @Environment(\.palette) private var palette
    @State private var enCours = false
    @State private var echec: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                Task { await presenter() }
            } label: {
                HStack(spacing: 8) {
                    if enCours { ProgressView().tint(palette.primary) }
                    Text(enCours ? TextesPasskey.enCours : TextesPasskey.bouton)
                }
            }
            .buttonStyle(.contour)
            .disabled(occupe || enCours)
            .accessibilityIdentifier("connexion.passkey")
            if let echec {
                MessageErreur(texte: echec).accessibilityIdentifier("connexion.passkey.echec")
            }
        }
        .sensoryFeedback(.error, trigger: echec) { _, nouveau in nouveau != nil }
    }

    private func presenter() async {
        guard reseau.enLigne else { return montrer(ErreurService.horsLigne.phrase) }
        montrer(nil)
        enCours = true
        defer { enCours = false }
        do {
            let email = try await parcours.service.connecterParPasskey(installation)
            await entrer(email)
        } catch let refus as ErreurPasskey {
            // Une feuille fermée n'est pas une erreur : l'écran reste tel qu'il était.
            montrer(refus.phrase)
        } catch {
            montrer(ErreurService.depuis(error).phrase)
        }
    }

    private func montrer(_ phrase: String?) {
        withAnimation(.snappy) { echec = phrase }
    }
}
