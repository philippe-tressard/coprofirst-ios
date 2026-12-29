// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Ce qu'une capture montre et que l'arbre d'accessibilité ne dit pas : une couleur, un voile.
/// Les points et les cadres sont ceux de l'écran, en points.
extension UIImage {
    /// La couleur d'un point, en « rrggbb ».
    func couleur(en point: CGPoint) throws -> String {
        let lus: [UInt8] = try octets(dans: CGRect(origin: point, size: .zero))
        let teintes: [String] = lus.prefix(3).map { (teinte: UInt8) -> String in String(format: "%02x", teinte) }
        return teintes.joined()
    }

    /// La plus sombre des luminances d'un cadre, de 0 (noir) à 255 (blanc).
    /// Les types sont écrits : d'un trait, le Xcode de la CI renonçait à typer la somme.
    func luminanceMinimale(dans cadre: CGRect) throws -> Int {
        let lus: [UInt8] = try octets(dans: cadre)
        var minimum: Int?
        for debut in stride(from: 0, to: lus.count, by: 4) {
            let rouge: Int = 299 * Int(lus[debut])
            let vert: Int = 587 * Int(lus[debut + 1])
            let bleu: Int = 114 * Int(lus[debut + 2])
            let luminance: Int = (rouge + vert + bleu) / 1000
            minimum = min(minimum ?? luminance, luminance)
        }
        return try XCTUnwrap(minimum)
    }

    /// Les pixels d'un cadre, quatre octets chacun ; un cadre vide se lit en un pixel.
    private func octets(dans cadre: CGRect) throws -> [UInt8] {
        let source = try XCTUnwrap(cgImage)
        let echelle: CGFloat = CGFloat(source.width) / size.width
        let largeur: Int = max(1, Int(cadre.width * echelle))
        let hauteur: Int = max(1, Int(cadre.height * echelle))
        let origine = CGPoint(x: cadre.minX * echelle, y: cadre.minY * echelle)
        let decoupe = CGRect(origin: origine, size: CGSize(width: largeur, height: hauteur))
        let extrait: CGImage = try XCTUnwrap(source.cropping(to: decoupe))
        var octets = [UInt8](repeating: 0, count: 4 * largeur * hauteur)
        let contexte = try XCTUnwrap(
            CGContext(
                data: &octets, width: largeur, height: hauteur, bitsPerComponent: 8, bytesPerRow: 4 * largeur,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexte.draw(extrait, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))
        return octets
    }
}
