// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import PhotosUI
import SwiftUI

/// Le sélecteur de photos du système : une image, sans demander l'accès à la photothèque. Ce qu'il
/// rend est préparé (`PhotoAEnvoyer`) avant tout. `essai` (API simulée) le remplace : un essai
/// d'interface ne pilote pas ce sélecteur.
struct ChoixDePhoto<Libelle: View>: View {
    let essai: Data?
    let choisie: (Data) -> Void
    let illisible: () -> Void
    @ViewBuilder let libelle: () -> Libelle
    @State private var element: PhotosPickerItem?
    @State private var ouvert = false

    var body: some View {
        // Un bouton et `.photosPicker` : le libellé de `PhotosPicker` est une fermeture `@Sendable`.
        Button {
            if let essai { Task { await traiter(essai) } } else { ouvert = true }
        } label: {
            libelle()
        }
        .photosPicker(isPresented: $ouvert, selection: $element, matching: .images)
        .onChange(of: element) { _, choisi in
            guard let choisi else { return }
            element = nil
            Task { await traiter(try? await choisi.loadTransferable(type: Data.self)) }
        }
    }

    private func traiter(_ donnees: Data?) async {
        let jpeg = await Task.detached { donnees.flatMap(PhotoAEnvoyer.preparer) }.value
        if let jpeg { choisie(jpeg) } else { illisible() }
    }
}

/// La photo et le nom en tête de « Informations personnelles », puis le geste, sur sa propre rangée :
/// deux cibles dans une rangée de liste partiraient d'un seul toucher.
struct RangeesPhoto: View {
    let compte: Compte
    let installation: Installation
    let essai: Data?
    let choisie: (Data) -> Void
    let illisible: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille
    @ScaledMetric(relativeTo: .headline) private var coteSuivi: CGFloat = 64

    var body: some View {
        let disposition =
            taille.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        disposition {
            ChoixDePhoto(essai: essai, choisie: choisie, illisible: illisible) {
                AvatarPersonne(
                    photo: compte.photo, initiales: AvatarPersonne.initiales(compte.prenom, compte.nom),
                    installation: installation, cote: min(coteSuivi, 96))
            }
            .buttonStyle(.borderless)
            .gesteEnLigne()
            .accessibilityLabel(compte.photo == nil ? TextesPhoto.sansPhoto : TextesPhoto.titre)
            VStack(alignment: .leading, spacing: 4) {
                Text(compte.nomAffiche).font(.headline).foregroundStyle(palette.text)
                Text(compte.email).font(.subheadline).foregroundStyle(palette.textMuted)
            }
        }
        .padding(.vertical, 2)
        // Le filet sur toute la largeur : aligné sur le nom, il tomberait à côté du geste.
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        ChoixDePhoto(essai: essai, choisie: choisie, illisible: illisible) {
            Text(compte.photo == nil ? TextesPhoto.ajouter : TextesPhoto.changer)
        }
        .gesteEnLigne()
        .accessibilityIdentifier("profil.photo.choisir")
    }
}

/// La feuille « Photo de profil » : l'aperçu rond tel que les autres le verront, qui la voit, envoyer.
/// Fermer pendant l'envoi l'abandonne.
struct FeuillePhoto: View {
    let envoi: EnvoiDePhoto
    let essai: Data?
    let envoyer: @Sendable (Data) async throws -> Void
    let reussi: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var fermer
    @ScaledMetric(relativeTo: .headline) private var coteSuivi: CGFloat = 200

    var body: some View {
        FeuilleDeSaisie(titre: TextesPhoto.titre, erreur: nil) {
            Section {
                VStack(spacing: 16) {
                    Image(uiImage: UIImage(data: envoi.jpeg) ?? UIImage())
                        .resizable()
                        .scaledToFill()
                        .frame(width: min(coteSuivi, 240), height: min(coteSuivi, 240))
                        .clipShape(.circle)
                        .accessibilityLabel(TextesPhoto.titre)
                        .accessibilityIdentifier("profil.photo.apercu")
                    Text(TextesPhoto.quiLaVoit)
                        .font(.footnote)
                        .foregroundStyle(palette.textMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let echec = envoi.echec {
                        MessageErreur(texte: echec) { Task { await valider() } }
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                ChoixDePhoto(essai: essai, choisie: envoi.choisir, illisible: envoi.illisible) {
                    Text(TextesPhoto.autre)
                }
                .disabled(envoi.enCours)
                .listRowBackground(palette.surface)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi.enCours, envoiEcrit: TextesPhoto.envoi, identifiant: "profil.photo.enregistrer"
            ) { await valider() }
        }
        .onDisappear { envoi.abandonner() }
    }

    private func valider() async {
        guard await envoi.envoyer(envoyer) else { return }
        reussi()
        fermer()
    }
}
