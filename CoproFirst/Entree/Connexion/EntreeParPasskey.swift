// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Se connecter avec une passkey », sous « Se connecter », comme sur le site (#725) :
/// aucune adresse à saisir, l'appareil propose les passkeys qu'il garde pour la résidence.
/// Par la feuille d'iOS ou par le navigateur, selon la VOIE de l'installation (#804) : le même
/// bouton ; quand elle ne s'offre pas, la phrase qui dit pourquoi, ou l'adresse où passer.
struct EntreeParPasskey: View {
    let installation: Installation
    let voie: VoiePasskey
    /// D'où vient l'adresse : la garde en décide avant d'ouvrir le navigateur (#82).
    let origine: OrigineAdresse
    /// Un autre geste court (le mot de passe part) : le bouton attend.
    let occupe: Bool
    /// Monte quand l'hôte vient d'être confirmé pour la passkey : le geste reprend.
    let reprise: Int
    /// La résidence s'ouvre par un second nom : passer à l'adresse qu'elle déclare.
    let passerA: (URL) -> Void
    /// Ce qui suit une session ouverte — le même chemin que le mot de passe ; l'adresse du compte.
    let entrer: (String?) async -> Void
    @Environment(Parcours.self) private var parcours
    @Environment(Reseau.self) private var reseau
    @Environment(\.palette) private var palette
    @State private var enCours = false
    @State private var echec: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if voie.offerte { bouton }
            if let phrase = voie.phrase {
                Text(phrase)
                    .font(.subheadline)
                    .foregroundStyle(palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("connexion.passkey.voie")
            }
            if case .adresseDeclaree(let adresse) = voie {
                Button(TextesPasskey.passerA(AdresseInstallation.enSaisie(adresse))) { passerA(adresse) }
                    .buttonStyle(.contour)
                    .disabled(occupe)
                    .accessibilityIdentifier("connexion.passkey.passerA")
            }
            if let echec {
                MessageErreur(texte: echec).accessibilityIdentifier("connexion.passkey.echec")
            }
        }
        .sensoryFeedback(.error, trigger: echec) { _, nouveau in nouveau != nil }
        .onChange(of: reprise) { Task { await presenter() } }
    }

    private var bouton: some View {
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
    }

    private func presenter() async {
        guard reseau.enLigne else { return montrer(ErreurService.horsLigne.phrase) }
        montrer(nil)
        enCours = true
        defer { enCours = false }
        do {
            if voie == .navigateur {
                // Un hôte jamais vu : rien ne s'ouvre, la garde demande d'abord de le confirmer.
                let compte = try await parcours.garde.connecterParLeNavigateur(installation, origine: origine)
                if let compte { await entrer(compte.email) }
            } else {
                await entrer(try await parcours.service.connecterParPasskey(installation))
            }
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
