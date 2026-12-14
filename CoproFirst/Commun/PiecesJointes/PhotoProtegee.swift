// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une photo de `/uploads/`, chargée par le service (session de l'installation), puis gardée
/// en mémoire le temps du lancement (`ImagesGardees.photos`, #607) : servie `no-store`, elle
/// était relue à chaque apparition (une liste qui défile, un retour à l'écran). Elle part avec
/// la session de l'hôte (`oublierCeQuiEstGarde`).
struct PhotoProtegee: View {
    let chemin: String
    let installation: Installation
    var remplir = true
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var echec = false

    private var demande: PhotoDemande { PhotoDemande(hote: installation.hote, chemin: chemin) }

    var body: some View {
        ZStack {
            palette.neutreFond
            if let image = ImagesGardees.photos.image(demande) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: remplir ? .fill : .fit)
                    .transition(.opacity)
            } else if echec {
                Image(systemName: "photo.badge.exclamationmark")
                    .font(.title2)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityLabel("Photo indisponible")
            } else {
                ProgressView()
            }
        }
        .animation(.smooth(duration: 0.2), value: ImagesGardees.photos.image(demande) != nil)
        .task(id: demande) {
            let (service, installation) = (parcours.service, installation)
            let image = await ImagesGardees.photos.charger(demande) {
                try await service.fichierConsultable($0.chemin, dans: installation)
            }
            echec = image == nil
        }
    }
}
