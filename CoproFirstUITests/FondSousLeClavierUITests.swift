// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le fond de la charte passe SOUS le clavier (#883). Arrêté à son bord, il laissait le blanc du
/// système dans les deux coins que découvre le clavier arrondi d'iOS 26, tant qu'on saisit.
///
/// La mesure se prend sur un champ de MOT DE PASSE : iOS retire son clavier des captures d'écran, et
/// ce qu'il couvre s'y lit. Le même retrait a fait croire à une bande blanche, clavier fermé.
final class FondSousLeClavierUITests: XCTestCase {
    @MainActor
    func testLeFondDUneFeuilleDescendSousLeClavier() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        let actuel = app.elementAcces("motDePasse.actuel")
        let ligne = app.libelleAcces("Modifier le mot de passe")
        XCTAssertTrue(app.amenerAuBout(ligne), "« Modifier le mot de passe », au bas du Profil")
        app.toucher(ligne, jusqua: actuel)
        app.saisir("secret", dans: actuel)
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "la feuille n'y touche pas le bord de l'écran")
        try comparer(app, capture: "fond-sous-le-clavier-feuille")
    }

    @MainActor
    func testLeFondDUnePageDescendSousLeClavier() throws {
        let app = LancementCaptures.lancer(ecran: "connexion")
        app.saisir("secret", dans: app.elementAcces("connexion.motDePasse"))
        try comparer(app, capture: "fond-sous-le-clavier-page")
    }

    /// Le bord gauche de l'écran, au-dessus du clavier puis dessous : la même couleur.
    @MainActor
    private func comparer(_ app: XCUIApplication, capture: String) throws {
        let clavier = app.keyboards.firstMatch
        XCTAssertTrue(clavier.apparait(), "le clavier du mot de passe")
        app.immobile(clavier)
        let fenetre = app.windows.firstMatch.frame, touches = clavier.frame
        // Un clavier matériel branché au simulateur : rien n'est couvert, rien ne se mesure.
        try XCTSkipIf(touches.minY > fenetre.maxY - 150, "INCONNU : aucun clavier logiciel à l'écran")

        LancementCaptures.capturer(capture)
        // Au bord gauche, dans la marge des cartes : au-dessus du clavier, puis sous sa première rangée. Pas
        // plus bas : au très grand texte, la barre d'onglets qu'il couvre ombre le contenu qui passe dessous.
        let image = XCUIScreen.main.screenshot().image
        let dessus = try Self.couleur(image, CGPoint(x: 4, y: fenetre.height * 0.5))
        let dessous = try Self.couleur(image, CGPoint(x: 4, y: touches.minY + 4))
        XCTAssertEqual(dessous, dessus, "le fond sous le clavier est celui de la charte")
    }

    /// La couleur d'un point de l'écran, en « rrggbb ».
    private static func couleur(_ image: UIImage, _ point: CGPoint) throws -> String {
        let source = try XCTUnwrap(image.cgImage)
        let echelle = CGFloat(source.width) / image.size.width
        let pixel = try XCTUnwrap(
            source.cropping(to: CGRect(x: point.x * echelle, y: point.y * echelle, width: 1, height: 1)))
        var octets = [UInt8](repeating: 0, count: 4)
        let contexte = try XCTUnwrap(
            CGContext(
                data: &octets, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexte.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return octets.prefix(3).map { String(format: "%02x", $0) }.joined()
    }
}
