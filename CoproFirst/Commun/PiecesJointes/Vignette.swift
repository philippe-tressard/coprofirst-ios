// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ImageIO
import UIKit

/// Une photo de `/uploads/` décodée à la taille où elle s'affiche (#619), pas entière : une
/// photo d'appareil (4032 × 3024) pèse 48 Mo décodée, pour un avatar de 72 points qui en
/// montre 216 de côté. La mémoire commune (`ImagesGardees.photos`, 96 Mo) n'en gardait que
/// deux, et l'annuaire relisait le réseau en défilant. Coup d'œil lit le FICHIER entier
/// (`PiecesLocales`), jamais cette mémoire.
enum Vignette {
    /// Le palier des côtés demandés, en pixels : une photo n'a que quelques entrées en mémoire
    /// (une par palier), pas une par point de cadre.
    static let palier = 128

    /// Le côté à demander pour un cadre de `taille` points, sur un écran d'`echelle` : le plus
    /// grand côté du cadre, en pixels, arrondi au palier supérieur. `nil` pour un cadre pas
    /// encore posé : rien ne se lit avant de savoir à quelle taille.
    static func cote(pour taille: CGSize, echelle: CGFloat) -> Int? {
        let pixels = Int((max(taille.width, taille.height) * echelle).rounded(.up))
        guard pixels > 0 else { return nil }
        return (pixels + palier - 1) / palier * palier
    }

    /// L'image décodée pour un `cote` de pixels : en entier (`remplir: false`, l'image tient
    /// dans le cadre), elle tient dans ce carré ; pour REMPLIR le cadre, c'est son petit côté
    /// qui le couvre — sinon recadrée puis agrandie, floue. Jamais plus grande que l'original.
    /// `cote` absent : l'image entière. Des octets illisibles : `nil`.
    static func decoder(_ donnees: Data, cote: Int?, remplir: Bool) -> UIImage? {
        guard let cote else { return UIImage(data: donnees) }
        guard let source = CGImageSourceCreateWithData(donnees as CFData, nil),
              let proprietes = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let largeur = proprietes[kCGImagePropertyPixelWidth] as? Int,
              let hauteur = proprietes[kCGImagePropertyPixelHeight] as? Int,
              largeur > 0, hauteur > 0
        else { return nil }
        let (grand, petit) = (max(largeur, hauteur), min(largeur, hauteur))
        let voulu = remplir ? Int((Double(cote) * Double(grand) / Double(petit)).rounded(.up)) : cote
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: min(voulu, grand),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// Le décodage d'une demande, pour `ImagesEnMemoire.charger`.
    static func decoder(pour demande: PhotoDemande) -> @Sendable (Data) -> UIImage? {
        let (cote, remplir) = (demande.cote, demande.remplir)
        return { decoder($0, cote: cote, remplir: remplir) }
    }
}
