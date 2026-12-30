// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import PhotosUI
import SwiftUI

/// Le sélecteur de photos du système : une image, sans demander l'accès à la photothèque. Ce qu'il
/// rend est préparé (`PhotoAEnvoyer`) avant tout. `essai` (API simulée) le remplace : un essai
/// d'interface ne pilote pas ce sélecteur.
struct ChoixDePhoto<Libelle: View>: View {
    let essai: Data?
    let lecture: LectureDePhoto
    /// La roue à côté du libellé pendant la lecture ; l'avatar n'en porte pas.
    var roue = false
    let choisie: (Data) -> Void
    let illisible: () -> Void
    @ViewBuilder let libelle: () -> Libelle
    @State private var element: PhotosPickerItem?
    @State private var ouvert = false

    var body: some View {
        // Un bouton et `.photosPicker` : le libellé de `PhotosPicker` est une fermeture `@Sendable`.
        Button {
            if let essai { lire { essai } } else { ouvert = true }
        } label: {
            if roue, lecture.enCours {
                HStack {
                    libelle()
                    Spacer()
                    ProgressView().accessibilityLabel(TextesFeuille.enCours)
                }
            } else {
                libelle()
            }
        }
        .photosPicker(isPresented: $ouvert, selection: $element, matching: .images)
        .onChange(of: element) { _, choisi in
            guard let choisi else { return }
            element = nil
            lire { try? await choisi.loadTransferable(type: Data.self) }
        }
    }

    private func lire(_ donnees: @escaping @Sendable () async -> Data?) {
        lecture.lire(donnees, choisie: choisie, illisible: illisible)
    }
}

/// La photo et le nom en tête de « Informations personnelles », puis chaque geste sur sa propre rangée :
/// deux cibles dans une rangée de liste partiraient d'un seul toucher.
struct RangeesPhoto: View {
    let compte: Compte
    let installation: Installation
    let essai: Data?
    let lecture: LectureDePhoto
    let choisie: (Data) -> Void
    let illisible: () -> Void
    /// `nil` : la résidence ne sait pas retirer une photo (`sert(.retraitPhoto)`).
    let retirer: (() async -> Void)?
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille
    @ScaledMetric(relativeTo: .headline) private var coteSuivi: CGFloat = 64
    /// Pendant un retrait, on ne choisit pas : la photo neuve pourrait partir avec l'ancienne.
    @State private var retraitEnCours = false

    var body: some View {
        let disposition =
            taille.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        disposition {
            ChoixDePhoto(essai: essai, lecture: lecture, choisie: choisie, illisible: illisible) {
                AvatarPersonne(
                    photo: compte.photo, initiales: AvatarPersonne.initiales(compte.prenom, compte.nom),
                    installation: installation, cote: min(coteSuivi, 96))
            }
            .buttonStyle(.borderless)
            .disabled(retraitEnCours)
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
        ChoixDePhoto(essai: essai, lecture: lecture, roue: true, choisie: choisie, illisible: illisible) {
            Text(compte.photo == nil ? TextesPhoto.ajouter : TextesPhoto.changer)
        }
        .disabled(retraitEnCours)
        .gesteEnLigne()
        .accessibilityIdentifier("profil.photo.choisir")
        if compte.photo != nil, let retirer {
            RangeeRetraitDePhoto(enCours: $retraitEnCours, retirer: retirer)
        }
    }
}

/// « Retirer la photo », sans confirmation comme le site : la retirer est aussi simple que l'ajouter.
private struct RangeeRetraitDePhoto: View {
    @Binding var enCours: Bool
    let retirer: () async -> Void

    var body: some View {
        Button(role: .destructive) {
            enCours = true
            Task {
                await retirer()
                enCours = false
            }
        } label: {
            HStack {
                Text(TextesPhoto.retirer)
                if enCours {
                    Spacer()
                    ProgressView().accessibilityLabel(TextesFeuille.enCours)
                }
            }
        }
        .disabled(enCours)
        .gesteEnLigne()
        .accessibilityIdentifier("profil.photo.retirer")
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
    @State private var lecture = LectureDePhoto()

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
                        MessageErreur(texte: echec, reessayer: envoi.aRefaire ? { Task { await valider() } } : nil)
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                ChoixDePhoto(
                    essai: essai, lecture: lecture, roue: true, choisie: envoi.choisir, illisible: envoi.illisible
                ) {
                    Text(TextesPhoto.autre)
                }
                .disabled(envoi.enCours)
                .listRowBackground(palette.surface)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi.enCours, envoiEcrit: TextesPhoto.envoi, actif: !lecture.enCours,
                identifiant: "profil.photo.enregistrer"
            ) { await valider() }
        }
        .onDisappear {
            lecture.abandonner()
            envoi.abandonner()
        }
    }

    private func valider() async {
        guard !lecture.enCours, await envoi.envoyer(envoyer) else { return }
        reussi()
        fermer()
    }
}
