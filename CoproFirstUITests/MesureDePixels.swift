// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Ce qu'une capture montre et que l'arbre d'accessibilité ne dit pas : une couleur, un voile.
/// Les points et les cadres sont ceux de l'écran, en points.
extension UIImage {
    /// La couleur d'un point, en « rrggbb ».
    func couleur(en point: CGPoint) throws -> String {
        try octets(dans: CGRect(origin: point, size: .zero)).prefix(3).map { String(format: "%02x", $0) }.joined()
    }

    /// La plus sombre des luminances d'un cadre, de 0 (noir) à 255 (blanc).
    func luminanceMinimale(dans cadre: CGRect) throws -> Int {
        let lus = try octets(dans: cadre)
        let luminances = stride(from: 0, to: lus.count, by: 4).map { debut in
            (299 * Int(lus[debut]) + 587 * Int(lus[debut + 1]) + 114 * Int(lus[debut + 2])) / 1000
        }
        return try XCTUnwrap(luminances.min())
    }

    /// Les pixels d'un cadre, quatre octets chacun ; un cadre vide se lit en un pixel.
    private func octets(dans cadre: CGRect) throws -> [UInt8] {
        let source = try XCTUnwrap(cgImage)
        let echelle = CGFloat(source.width) / size.width
        let largeur = max(1, Int(cadre.width * echelle)), hauteur = max(1, Int(cadre.height * echelle))
        let extrait = try XCTUnwrap(source.cropping(to: CGRect(
            x: cadre.minX * echelle, y: cadre.minY * echelle, width: CGFloat(largeur), height: CGFloat(hauteur))))
        var octets = [UInt8](repeating: 0, count: 4 * largeur * hauteur)
        let contexte = try XCTUnwrap(
            CGContext(
                data: &octets, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: 4 * largeur,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexte.draw(extrait, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))
        return octets
    }
}
