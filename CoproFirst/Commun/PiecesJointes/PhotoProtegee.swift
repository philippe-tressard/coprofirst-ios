// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une photo de `/uploads/`, chargée par le service (session de l'installation), puis gardée
/// en mémoire le temps du lancement (`ImagesGardees.photos`, #607) : servie `no-store`, elle
/// était relue à chaque apparition (une liste qui défile, un retour à l'écran). Elle part avec
/// la session de l'hôte (`oublierCeQuiEstGarde`). Affichée, la vue tient sa photo : la mémoire
/// commune, plafonnée, peut l'avoir rendue sans que l'écran retombe sur la roue. Elle se lit à
/// la taille de son CADRE (`Vignette`, #619) — mesurée sur le fond, que l'image qui remplit
/// déborde —, une fois le cadre posé ; avant, une taille déjà gardée de la photo s'affiche, et un
/// cadre qui change (rotation, texte agrandi) garde l'image d'avant jusqu'à la nouvelle.
struct PhotoProtegee: View {
    let chemin: String
    let installation: Installation
    var remplir = true
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @Environment(\.displayScale) private var echelle
    @Environment(\.gardeHorsLigne) private var garder
    @State private var echec = false
    @State private var taille = CGSize.zero
    /// La photo lue pour la demande affichée, tenue tant que la vue est là.
    @State private var lue: (demande: PhotoDemande, image: UIImage)?

    private var demande: PhotoDemande {
        PhotoDemande(hote: installation.hote, chemin: chemin, cote: Vignette.cote(pour: taille, echelle: echelle),
                     remplir: remplir, garder: garder)
    }
    private var image: UIImage? {
        let demande = demande
        if let gardee = ImagesGardees.photos.image(demande) { return gardee }
        if let lue, lue.demande.hote == demande.hote, lue.demande.chemin == chemin { return lue.image }
        // Le cadre pas encore mesuré : une autre taille déjà gardée plutôt que la roue.
        guard demande.cote == nil else { return nil }
        return ImagesGardees.photos.image { $0.hote == demande.hote && $0.chemin == chemin }
    }

    var body: some View {
        // Le cadre se mesure sur le fond, l'image par-dessus : un ZStack prend la taille de
        // l'image qui remplit, et y place aussi le fond — la mesure suivait l'image (#619).
        palette.neutreFond
            .onGeometryChange(for: CGSize.self, of: \.size) { taille = $0 }
            .overlay {
                if let image {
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
            .animation(.smooth(duration: 0.2), value: image != nil)
            .task(id: demande) {
                guard demande.cote != nil else { return }  // le cadre pas encore posé
                // Une autre photo s'affiche : son échec ne vaut pas pour celle-ci, la roue d'abord.
                if image == nil { echec = false }
                let (service, installation) = (parcours.service, installation)
                let image = await ImagesGardees.photos.charger(demande, lire: {
                    try await service.fichierConsultable($0.chemin, dans: installation, garder: $0.garder)
                }, decoder: Vignette.decoder(pour: demande))
                lue = image.map { (demande, $0) }
                echec = image == nil
            }
    }
}
