// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le contenu qui défile passe SOUS le voile de la barre, jamais à nu entre ses boutons (#885). iOS 27
/// ne le pose que sous un titre : la cloche, dont les boutons prennent sa place, la porte du compte et, en très grand
/// texte, une feuille de saisie, dont le titre est dans le contenu, n'en avaient pas. Au clair, le texte à nu est presque noir.
/// La CI, sous iOS 26.5, ne peut pas voir ce défaut : le poste seul.
final class VoileDeBarreUITests: XCTestCase {
    @MainActor
    func testLaClocheSeVoileEnDefilant() throws {
        let app = LancementCaptures.lancer(arguments: ["-notifications", "40", "-theme", "clair"])
        let gauche = app.elementAcces("notifications.toutMarquerLu")
        let droite = app.elementAcces("notifications.modifier")
        app.toucher(app.elementAcces("cloche"), jusqua: droite)
        XCTAssertTrue(gauche.apparait())
        try voile(app, de: gauche.frame.maxX, a: droite.frame.minX, ligne: droite.frame, capture: "voile-cloche")
    }

    @MainActor
    func testLaPorteDuCompteSeVoileEnDefilant() throws {
        let app = LancementCaptures.lancer(taille: .ax5, arguments: ["-compte", "temporaire", "-theme", "clair"])
        let sortie = app.elementAcces("residence.deconnecter")
        XCTAssertTrue(sortie.apparait())
        let bord = app.elementAcces("motDePasse.titre").frame.maxX
        try voile(app, de: sortie.frame.maxX, a: bord, ligne: sortie.frame, capture: "voile-porte")
    }

    /// #900 — en très grand texte, une feuille de saisie dit son titre dans le contenu, pas dans la barre.
    @MainActor
    func testUneFeuilleDeSaisieSeVoileEnDefilant() throws {
        let app = LancementCaptures.lancer(
            taille: .ax5,
            arguments: ["-compte", "conseil", "-lien", "https://tilleuls.example.com/tickets/41", "-theme", "clair"])
        let annuler = app.libelleAcces("Annuler")
        let modifier = app.elementAcces("affaire.modifier")
        XCTAssertTrue(app.attendreDetailAffaire("A-0041"))
        app.toucher(modifier, jusqua: annuler)
        let enregistrer = app.elementAcces("modifier.enregistrer")
        XCTAssertTrue(enregistrer.apparait())
        try voile(app, de: annuler.frame.maxX, a: enregistrer.frame.minX, ligne: annuler.frame,
            capture: "voile-feuille", pas: 30)  // le titre et le premier en-tête, gris, passent avant le texte noir
    }

    /// Descend par petits pas, et garde le plus sombre de ce que la barre laisse voir entre `de` et `a`.
    @MainActor
    private func voile(
        _ app: XCUIApplication, de: CGFloat, a: CGFloat, ligne: CGRect, capture: String, pas: Int = 10
    ) throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("avant iOS 27, le système pose un fondu") }
        let marge: CGFloat = 14
        let largeur: CGFloat = a - de - 2 * marge
        let cadre = CGRect(x: de + marge, y: ligne.minY, width: largeur, height: ligne.height)
        // L'iPhone pliable fermé : « Tout marquer lu » et « Modifier » s'y touchent presque.
        try XCTSkipIf(cadre.width < 20, "INCONNU : rien ne se lit entre les boutons sur cet écran")
        let fenetre = app.windows.firstMatch
        var plusSombre = 255
        // Un premier pas assez long pour replier le grand titre : en deçà, la liste revient à sa place.
        let arrivees: [CGFloat] = [0.5] + [CGFloat](repeating: 0.66, count: pas)
        for arrivee in arrivees {
            fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(
                forDuration: 0.05, thenDragTo: fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: arrivee)),
                withVelocity: 200, thenHoldForDuration: 0.4)
            let vu = try XCUIScreen.main.screenshot().image.luminanceMinimale(dans: cadre)
            plusSombre = min(plusSombre, vu)
        }
        LancementCaptures.capturer(capture)
        XCTAssertGreaterThan(plusSombre, 90, "le texte ne se lit pas à nu entre les boutons")
    }
}
