// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

// Une urgence se voit à l'épaisseur de son liseré (arbitrage n° 128 du site) : 8 points, au Fil
// comme dans Dossiers. Jugé sur le RENDU des deux cartes, pas sur la constante qu'elles lisent.

private let echelle: CGFloat = 2

/// Ce qui est peint au bord gauche d'une carte, à mi-hauteur : où finit la bande qui n'est pas
/// le fond de la carte (en points d'image, filet compris), et si elle est rouge. Sans liseré,
/// seul le filet s'écarte du fond.
@MainActor
private func bordGauche(_ carte: some View, _ schema: ColorScheme) throws -> (fin: Int, rouge: Bool) {
    let rendu = ImageRenderer(content: carte.frame(width: 340).environment(\.colorScheme, schema))
    rendu.scale = echelle
    let image = try #require(rendu.cgImage)
    let (largeur, hauteur) = (image.width, image.height)
    var points = [UInt8](repeating: 0, count: largeur * hauteur * 4)
    let espace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    try points.withUnsafeMutableBytes { octets in
        let contexte = try #require(CGContext(
            data: octets.baseAddress, width: largeur, height: hauteur, bitsPerComponent: 8,
            bytesPerRow: largeur * 4, space: espace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexte.draw(image, in: CGRect(x: 0, y: 0, width: largeur, height: hauteur))
    }
    let rangee = hauteur / 2 * largeur
    func point(_ x: Int) -> [Int] { (0..<3).map { Int(points[(rangee + x) * 4 + $0]) } }
    // À 12 points du bord : au-delà du liseré, en deçà du contenu — le fond de la carte.
    let fond = point(Int(12 * echelle))
    let fin = (0..<Int(12 * echelle)).last { point($0) != fond }.map { $0 + 1 } ?? 0
    let milieu = point(Int(Mise.lisereUrgent / 2 * echelle))
    return (fin, milieu[0] - milieu[1] > 60 && milieu[0] - milieu[2] > 60)
}

@MainActor
@Test(arguments: [ColorScheme.light, .dark])
func leLisereDUneUrgenceFaitHuitPointsAuFilEtDansDossiers(schema: ColorScheme) throws {
    let element = try #require(Apercu.fil.first { $0.lisereRouge })
    let affaire = try #require(Apercu.affaires.first { $0.urgente })
    let auFil = try bordGauche(CarteDuFil(element: element), schema)
    let auxDossiers = try bordGauche(CarteAffaire(affaire: affaire), schema)
    #expect(auFil.fin == Int(8 * echelle) && auFil.rouge, "au Fil : \(auFil)")
    #expect(auxDossiers.fin == auFil.fin && auxDossiers.rouge, "Dossiers \(auxDossiers), Fil \(auFil)")
}

/// Les cas zéro : sans urgence, et une urgente archivée, le bord n'a que son filet.
@MainActor
@Test(arguments: [ColorScheme.light, .dark])
func sansUrgenceAucunLisere(schema: ColorScheme) throws {
    let filet = Int(1 * echelle)
    let element = try #require(Apercu.fil.first { !$0.lisereRouge })
    let calme = try #require(Apercu.affaires.first { !$0.urgente })
    let pressee = try #require(Apercu.affaires.first { $0.urgente })
    #expect(try bordGauche(CarteDuFil(element: element), schema).fin <= filet)
    #expect(try bordGauche(CarteAffaire(affaire: calme), schema).fin <= filet)
    #expect(try bordGauche(CarteAffaire(affaire: pressee, archive: true), schema).fin <= filet)
}
