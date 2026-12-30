// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La tranche du carnet sous l'heure (#852), que seul l'iPhone pliable OUVERT montre : iOS
/// n'y réserve une bande à l'heure que depuis iOS 27.1, que la CI n'a pas. Au poste seulement,
/// charnière ouverte : `DESTINATION="platform=iOS Simulator,id=<iPhone Duo>"
/// bash scripts/tests-simulateur.sh -only-testing:CoproFirstUITests/CarnetDuPliableUITests`.
/// Ce que l'app en décide se prouve partout dans `CarnetTests`. `XCUIDevice.orientation` ne tourne
/// pas le Duo ouvert (mesuré, iOS 27.2) : l'autre sens et le portrait se regardent à la main.
final class CarnetDuPliableUITests: XCTestCase {
    /// Plus bas, le coin arrondi de l'écran rogne la fin d'un libellé : « À propos » à 4 points du
    /// bord perdait son « s » ; à 10, il est entier, même sous une entrée de deux lignes (captures
    /// masquées, iPhone Duo, iOS 27.2, 27/12/2026). Une seule règle, toutes langues.
    private static let coin: CGFloat = 10

    /// Une entrée qui commence plus bas ne montre rien : son image, 3 points plus bas, est effacée.
    private static let horsDeVue: CGFloat = 13

    /// Le bas de l'heure et de la batterie (mesuré, iOS 27.2), à l'arrondi près.
    private static let sousLHeure: CGFloat = 123.5

    override func setUpWithError() throws {
        try XCTSkipUnless(XCUIApplication.pliable, "la bande de l'heure : iPhone pliable ouvert")
    }

    @MainActor
    func testEnFrancais() throws {
        try verifierChaqueCompte("francais", arguments: [])
    }

    @MainActor
    func testEnAnglais() throws {
        try verifierChaqueCompte("anglais", arguments: ["-AppleLanguages", "(en)", "-AppleLocale", "en_GB"])
    }

    @MainActor
    func testAuTresGrandTexte() throws {
        try verifierChaqueCompte("grand-texte", taille: .ax5, arguments: [])
    }

    /// Deux libellés sur deux lignes, « Co-owners' council area » et une page que la résidence a
    /// renommée : douze entrées tiennent encore, l'image réduite.
    @MainActor
    func testDeuxLibellesSurDeuxLignes() throws {
        let app = LancementCaptures.lancer(
            arguments: ["-compte", "conseil", "-page-renommee", "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"])
        try verifier(app, toutTient: true, nombre: 12, capture: "duo-deux-lignes-12")
    }

    /// Le clavier ne resserre pas les intercalaires : leur écart se choisit sans lui.
    @MainActor
    func testLeClavierNeDeplacePasLesIntercalaires() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "administrateur-seul"])
        let champ = app.elementAcces("admin.utilisateurs.recherche")
        app.toucher(app.elementAcces("carnet.admin"), jusqua: app.elementAcces("onglet.utilisateurs"))
        app.toucherLOnglet(app.elementAcces("onglet.utilisateurs"), jusqua: champ)
        let premier = app.elementAcces("carnet.tableau-de-bord")
        let avant = try premier.snapshot().frame
        app.toucher(champ)
        XCTAssertTrue(app.keyboards.firstMatch.apparait(), "le clavier")
        LancementCaptures.capturer("duo-clavier")
        XCTAssertEqual(try premier.snapshot().frame.height, avant.height, accuracy: 0.5, "même écart sous le clavier")
        // Ouvert, il couvre le bas de la colonne (#895) : la touche Rechercher rend les intercalaires.
        app.fermerParRechercher(champ)
        app.toucher(app.elementAcces("carnet.a-propos"), jusqua: app.elementRetenu("carnet.a-propos"))
    }

    /// Les comptes d'essai par nombre d'intercalaires, Profil et À propos compris : à la taille par
    /// défaut, la colonne tient en se resserrant, sauf à treize (un administrateur membre du
    /// conseil), où elle défile comme au très grand texte.
    @MainActor
    private func verifierChaqueCompte(
        _ rendu: String, taille: LancementCaptures.Taille = .parDefaut, arguments: [String]
    ) throws {
        let comptes = [("resident", 9), ("administrateur-seul", 10), ("conseil", 12), ("administrateur", 13)]
        for (compte, nombre) in comptes {
            let app = LancementCaptures.lancer(taille: taille, arguments: ["-compte", compte] + arguments)
            try verifier(
                app, toutTient: taille == .parDefaut && nombre < 13, nombre: nombre, capture: "duo-\(rendu)-\(nombre)")
        }
    }

    /// Une seule colonne à droite : l'heure, puis les intercalaires, au bord de l'écran. Aucun
    /// ne recouvre l'heure ni ne passe sous la cible du doigt ; chacun s'ouvre d'un toucher, le
    /// dernier compris ; et les boutons de la page restent dans la page — iOS les descendait
    /// dans la bande, par-dessus eux, dès que la page la touchait (`BandeDeLHeure.filet`).
    @MainActor
    private func verifier(_ app: XCUIApplication, toutTient: Bool, nombre: Int, capture: String) throws {
        let premier = app.elementAcces("carnet.tableau-de-bord")
        XCTAssertTrue(premier.apparait(), "le carnet : la charnière du simulateur est-elle ouverte ?")
        LancementCaptures.capturer(capture)

        let entrees = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'carnet.'"))
            .allElementsBoundByIndex.map { ($0.identifier, $0.frame) }
            .filter { !["carnet.veille", "carnet.lendemain"].contains($0.0) }
        XCTAssertEqual(entrees.count, nombre, "toutes les pages, Profil et À propos")
        let ecran = app.ecran
        for (id, cadre) in entrees {
            XCTAssertGreaterThanOrEqual(cadre.minY, Self.sousLHeure, "\(id) : sous l'heure et la batterie")
            XCTAssertGreaterThanOrEqual(cadre.height, 43.9, "\(id) : la cible du doigt")
            XCTAssertGreaterThan(cadre.maxX, ecran.maxX - 10, "\(id) : dans la bande de l'heure, pas à côté d'elle")
        }

        // Avant tout toucher, la dernière est entière ou hors de vue, jamais coupée.
        let derniere = try XCTUnwrap(entrees.max { $0.1.maxY < $1.1.maxY }).1
        if toutTient {
            XCTAssertLessThanOrEqual(derniere.maxY, ecran.maxY - Self.coin, "la dernière, entière avant tout toucher")
        } else {
            XCTAssertTrue(
                derniere.maxY <= ecran.maxY - Self.coin || derniere.minY >= ecran.maxY - Self.horsDeVue,
                "la dernière, coupée avant tout toucher : \(derniere)")
        }

        for (id, _) in entrees {
            app.toucher(app.elementAcces(id), jusqua: app.elementRetenu(id))
            let pastille = app.elementAcces("pastille.residence")
            XCTAssertTrue(pastille.apparait(), "\(id) : « où suis-je »")
            let ouvert = try app.elementRetenu(id).snapshot().frame
            XCTAssertLessThan(
                try pastille.snapshot().frame.maxX, ouvert.minX, "\(id) : les boutons restent dans la page")
            XCTAssertGreaterThanOrEqual(ouvert.minY, Self.sousLHeure, "\(id) : ouvert sans passer derrière l'heure")
            XCTAssertLessThanOrEqual(
                ouvert.maxY, ecran.maxY - Self.coin, "\(id) : ouvert, entier au-dessus du coin arrondi")
        }
        LancementCaptures.capturer(capture + "-fin")
    }
}
