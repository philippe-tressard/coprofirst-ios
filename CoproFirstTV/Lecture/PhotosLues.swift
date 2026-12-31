// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

/// Les photos d'une tuile ouverte, entières et côte à côte sous le texte (#928), lues avec le jeton
/// de la TV. Leur place et leur décalage sont ceux de `RangeeDePhotos` ; la rangée n'est pas coupée
/// à ses bords : une photo passe sous la marge jusqu'au bord de la tuile, et dit qu'il en reste.
struct PhotosLues: View {
    let source: SourcePhoto
    let diffusion: DiffusionDuFil
    let defilement: DefilementDeLecture
    /// Ce qu'on sait d'une photo : rien encore, son image, ou qu'elle ne se lit pas.
    private enum Lue { case image(UIImage), illisible }
    @State private var lues: [Int: Lue] = [:]
    @Environment(\.palette) private var palette
    @Environment(\.displayScale) private var echelle

    var body: some View {
        let rangee = defilement.photos
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: rangee.hauteur)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { defilement.photos.largeurVue = $0 }
            // Dit par la fenêtre de la rangée, avant les photos posées dessus : elles la débordent, et le
            // cadre de VoiceOver sortirait de l'écran avec elles.
            .accessibilityElement()
            .accessibilityLabel(EcranDeHall.photos(rangee.nombre))
            .accessibilityValue(defilement.photosVues ?? "")
            .accessibilityIdentifier("hall.lecture.photos")
            .overlay(alignment: .leading) {
                Group {
                    if defilement.parPages {
                        // Le mouvement réduit : la page suivante paraît en fondu, comme au carrousel.
                        cote(rangee).id(rangee.decalage).transition(.opacity)
                    } else {
                        cote(rangee)
                    }
                }
                .accessibilityHidden(true)
            }
            .animation(defilement.glissement, value: rangee.decalage)
            .padding(.top, MiseTV.joint)
            .task(id: source) { await lire() }
    }

    private func cote(_ rangee: RangeeDePhotos) -> some View {
        let largeurs = rangee.largeurs
        return HStack(spacing: rangee.joint) {
            ForEach(largeurs.indices, id: \.self) { rang in
                photo(rang).frame(width: largeurs[rang], height: rangee.hauteur)
            }
        }
        .fixedSize()
        .offset(x: -rangee.decalage)
        .animation(defilement.parPages ? nil : .easeOut(duration: 0.25), value: rangee.repondues)
    }

    @ViewBuilder
    private func photo(_ rang: Int) -> some View {
        let forme = RoundedRectangle(cornerRadius: MiseTV.rayon, style: .continuous)
        switch lues[rang] {
        case .image(let image):
            Image(uiImage: image).resizable().scaledToFit().clipShape(forme).transition(.opacity)
        case .illisible:
            palette.neutreFond
                .overlay {
                    Label(EcranDeHall.photoIndisponible, systemImage: "photo.badge.exclamationmark")
                        .font(.callout)
                        .foregroundStyle(palette.textMuted)
                }
                .clipShape(forme)
        case nil:
            palette.neutreFond.overlay { ProgressView() }.clipShape(forme)
        }
    }

    /// L'une après l'autre, dans l'ordre : chacune prend sa vraie largeur dès qu'elle arrive,
    /// décodée à la taille où elle s'affiche (`Vignette`, #619), hors du fil principal.
    private func lire() async {
        let hauteur = defilement.photos.hauteur
        let cote = Vignette.cote(pour: CGSize(width: hauteur * 16 / 9, height: hauteur), echelle: echelle)
        for rang in 0..<defilement.photos.nombre {
            let donnees = await diffusion.photo(rang, de: source)
            guard !Task.isCancelled else { return }
            let image = await Task.detached {
                donnees.flatMap { Vignette.decoder($0, cote: cote, remplir: false) }
            }.value
            lues[rang] = image.map(Lue.image) ?? .illisible
            defilement.photos.recevoir(rang, proportion: image.map { $0.size.width / $0.size.height })
        }
    }
}
