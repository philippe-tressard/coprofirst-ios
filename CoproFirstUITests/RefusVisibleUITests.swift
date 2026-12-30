// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// #903 — un refus qui apparaît dans une feuille se voit, sans avoir à la faire défiler. Toujours
/// en AX5 : à la taille par défaut, la feuille tient à l'écran et rien ne se prouve. La phrase
/// n'est jamais AMENÉE par le test : `amener` ferait le défilement que l'app doit faire.
final class RefusVisibleUITests: XCTestCase {
    @MainActor
    func testEnAX5LeRefusDeLaPhotoSeVoit() throws {
        let app = LancementCaptures.lancer(
            taille: .ax5, arguments: ["-compte", "resident", "-photo-choisie", "-photo-refusee"])
        app.ouvrirLeProfil()
        let choisir = app.elementAcces("profil.photo.choisir")
        XCTAssertTrue(app.amener(choisir), "le geste de la photo")
        app.toucher(choisir, jusqua: app.elementAcces("profil.photo.apercu"))
        app.toucher(app.elementAcces("profil.photo.enregistrer"))
        XCTAssertTrue(seLit("Image trop grande", dans: app), "la phrase du serveur, entière à l'écran")
        LancementCaptures.capturer("refus-photo")
    }

    /// La feuille est défilée sur le champ du code : la phrase se pose en tête, hors de vue.
    @MainActor
    func testEnAX5LeRefusDUneFeuilleDefileeSeVoit() throws {
        let (app, code) = ouvrirLaDeclaration()
        app.saisir("A4F21C07", dans: code)
        app.toucher(app.elementAcces("acces.feuille.enregistrer"), jusqua: phrase("déjà enregistré", dans: app))
        XCTAssertTrue(seLit("déjà enregistré", dans: app), "la phrase du serveur, à l'écran")
        LancementCaptures.capturer("refus-acces")
    }

    /// Le code vide se refuse dans l'app, sans rien effacer : la même phrase, redite après être
    /// redescendu, ne change aucun état et ne revient que parce que l'envoi se compte.
    @MainActor
    func testEnAX5LaMemePhraseRediteSeRevoit() throws {
        let (app, code) = ouvrirLaDeclaration()
        let envoyer = app.elementAcces("acces.feuille.enregistrer")
        let refus = phrase("Saisissez un code", dans: app)
        app.toucher(envoyer, jusqua: refus)
        XCTAssertTrue(seLit("Saisissez un code", dans: app), "la phrase de l'app, à l'écran")
        _ = refus.demeure(Attente.sonde)
        let place = refus.frame
        app.toucher(envoyer, jusqua: refus)
        _ = refus.demeure(Attente.sonde)
        XCTAssertEqual(refus.frame, place, "déjà à l'écran : redite, rien ne bouge")
        XCTAssertTrue(app.amener(code), "redescendre au champ")
        XCTAssertFalse(estEntier(refus, dans: app), "la phrase est sortie de l'écran")
        app.toucher(envoyer, jusqua: refus)
        XCTAssertTrue(seLit("Saisissez un code", dans: app), "la même phrase, redite, se revoit")
    }

    /// « Déclarer un accès existant », défilée jusqu'au champ du code.
    @MainActor
    private func ouvrirLaDeclaration() -> (XCUIApplication, XCUIElement) {
        let app = LancementCaptures.lancer(
            taille: .ax5, arguments: ["-lien", "https://tilleuls.example.com/mon-lot"])
        let gestes = app.elementAcces("acces.gestes")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: gestes)
        app.choisir(app.elementAcces("acces.geste.declarer"), dans: gestes, jusqua: app.libelleAcces("Annuler"))
        let code = app.elementAcces("acces.declarer.code")
        XCTAssertTrue(app.amener(code), "le champ du code")
        return (app, code)
    }

    @MainActor
    private func phrase(_ extrait: String, dans app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", extrait)).firstMatch
    }

    /// La phrase vient à l'écran, tout entière, le temps d'un défilement animé.
    @MainActor
    private func seLit(_ extrait: String, dans app: XCUIApplication) -> Bool {
        let phrase = phrase(extrait, dans: app)
        guard phrase.apparait() else { return false }
        Attente.repeter(auPlus: 5, tantQue: !estEntier(phrase, dans: app)) { _ = phrase.demeure(Attente.sonde) }
        return estEntier(phrase, dans: app)
    }

    /// Sous « Annuler », donc sous la barre de la feuille, et au-dessus du bas de l'écran.
    @MainActor
    private func estEntier(_ phrase: XCUIElement, dans app: XCUIApplication) -> Bool {
        guard phrase.exists else { return false }
        let barre = app.libelleAcces("Annuler").frame.maxY
        let fenetre = app.windows.firstMatch.frame
        return Attente.entier(
            phrase.frame,
            dans: CGRect(x: fenetre.minX, y: barre, width: fenetre.width, height: fenetre.maxY - barre),
            fenetre: fenetre)
    }
}
