// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Langue », 🇫🇷 Français ou 🇬🇧 English (#540) — entre la saisie d'une affaire et le thème,
/// comme le Profil du site (`ChoixLangue.svelte`, coprofirst#3299).
///
/// Le choix vit sur le COMPTE (`langue`, PATCH /auth/me) : il suit l'utilisateur sur tous
/// ses appareils, et le serveur rend ses messages dans cette langue. Ce qui est coché est
/// le choix servi, sinon la langue appliquée — celle de l'appareil tant que le compte n'a
/// rien choisi. Le choix enregistré, le profil se relit et l'app entière se redessine dans
/// la nouvelle langue (`langueAppliquee`) : un geste rare, sans animation. Un refus remet
/// la pastille où elle était, et le dit. L'app sans catalogue anglais : la section se tait.
struct SectionLangue: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    /// Le choix en cours d'envoi ; `nil` : celui que le compte a.
    @State private var demande: Langue?
    @State private var refus: String?

    private var coche: Langue {
        demande ?? Langue.effective(choix: parcours.ouverteAJour?.profil?.langue)
    }

    var body: some View {
        if Langue.embarquees.count > 1 {
            Section {
                Picker("Langue de l'interface", selection: Binding(get: { coche }, set: { choisir($0) })) {
                    ForEach(Langue.embarquees, id: \.self) { langue in
                        // Le drapeau décore, le nom se lit : VoiceOver dit « Français », pas
                        // « drapeau : France, Français ».
                        Text(verbatim: "\(langue.drapeau) \(langue.nom)")
                            .accessibilityLabel(Text(verbatim: langue.nom))
                            .tag(langue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .gesteEnLigne()
                .disabled(demande != nil)
                .listRowBackground(palette.surface)
                .accessibilityIdentifier("profil.langue")
            } header: {
                Text("Langue").styleLibelle()
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(
                        """
                        Ce choix vaut pour votre compte, sur tous vos appareils. Les textes rédigés par la \
                        copropriété restent dans leur langue.
                        """)
                    if let refus {
                        Text(refus).foregroundStyle(palette.danger).transition(.opacity)
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: coche)
        }
    }

    private func choisir(_ langue: Langue) {
        guard langue != coche, demande == nil else { return }
        demande = langue
        refus = nil
        Task {
            do {
                try await parcours.serviceProfil.choisirLangue(langue, dans: installation)
                // Le choix enregistré s'applique AUSSITÔT, au profil gardé : une relecture qui
                // échouerait (`rafraichirProfil` se tait) ne laisse pas le compte en anglais et
                // l'app en français. La relecture suit, pour le reste du profil.
                if let ouverte = parcours.ouverteAJour, var profil = ouverte.profil {
                    profil.langue = langue.rawValue
                    parcours.connues.noter(profil, pour: ouverte)
                }
                await parcours.rafraichirProfil()
            } catch {
                refus = ErreurService.phrase(error, sinon: Langue.texte("La langue n'a pas pu être enregistrée"))
            }
            demande = nil
        }
    }
}
