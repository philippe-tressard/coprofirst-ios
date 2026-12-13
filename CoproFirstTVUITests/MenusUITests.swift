// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Les menus Alertes, Fil et Communauté de la barre (#582), au simulateur Apple TV, sur le serveur
/// simulé : chacun s'atteint depuis l'Accueil, se parcourt à la télécommande, et ouvre en plein
/// écran ce qui a le focus. Parcourir un menu est un geste : l'inactivité attend qu'on s'arrête.
final class MenusUITests: XCTestCase {
    @MainActor
    private func lancer(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication.tvSimulee(["-sans-cadence"] + arguments)
        XCTAssertTrue(app.focalise("hall.tuile.alertes"), "l'Accueil est posé")
        return app
    }

    /// Descend de la barre dans la page jusqu'à ce que `cible` ait le focus.
    @MainActor
    private func descendreJusqua(_ cible: XCUIElement) -> Bool {
        var glisses = 0
        while glisses < 3, !cible.attendre("hasFocus == true", pendant: Attente.sonde) {
            XCUIRemote.shared.press(.down)
            glisses += 1
        }
        return cible.attendre("hasFocus == true")
    }

    /// La pastille d'une rubrique — pas « Tout » — qui a le focus.
    @MainActor
    private func rubriqueFocalisee(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@ AND identifier != %@ AND hasFocus == true",
                "hall.menu.fil.rubrique.", "hall.menu.fil.rubrique.Tout")
        ).firstMatch
    }

    /// Toute la cloche, lues comprises ; celle qui a le focus se lit à droite, et s'ouvre d'un clic.
    @MainActor
    func testLeMenuAlertesListeLaClocheEtOuvreUneAlerte() {
        let app = lancer()
        XCTAssertTrue(app.allerAuMenu("Alertes", page: "hall.menu.alertes"))
        for id in [5, 4, 3, 2] {
            XCTAssertTrue(app.parIdentifiant("hall.alertes.alerte.\(id)").apparait(), "l'alerte \(id), lue ou non")
        }
        XCTAssertTrue(descendreJusqua(app.parIdentifiant("hall.alertes.alerte.5")))
        XCTAssertTrue(app.parIdentifiant("hall.alertes.apercu").exists)
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(app.focalise("hall.alertes.alerte.4"))
        XCUIRemote.shared.press(.select)
        let lecture = app.parIdentifiant("hall.lecture")
        XCTAssertTrue(lecture.apparait())
        XCTAssertEqual(lecture.value as? String, "alerte.4")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(lecture.disparait())
        XCTAssertTrue(app.focalise("hall.alertes.alerte.4"), "Retour rend le focus à l'alerte")
    }

    /// Le Fil entier, filtré par rubrique ; une carte s'ouvre d'un clic.
    @MainActor
    func testLeMenuFilFiltreParRubriqueEtOuvreUneCarte() {
        let app = lancer()
        XCTAssertTrue(app.allerAuMenu("Fil", page: "hall.menu.fil"))
        let tout = app.parIdentifiant("hall.menu.fil.rubrique.Tout")
        XCTAssertTrue(descendreJusqua(tout))
        XCTAssertTrue(tout.attendre("isSelected == true"), "« Tout » est retenu d'abord")
        XCUIRemote.shared.press(.right)
        let rubrique = rubriqueFocalisee(app)
        XCTAssertTrue(rubrique.apparait())
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(rubrique.attendre("isSelected == true"), "la rubrique choisie est retenue")
        XCUIRemote.shared.press(.down)
        let carte = app.descendants(matching: .any).matching(
            NSPredicate(
                format: "(identifier BEGINSWITH %@ OR identifier BEGINSWITH %@) AND hasFocus == true",
                "hall.menu.fil.carte.", "hall.menu.fil.urgence.")
        ).firstMatch
        XCTAssertTrue(carte.apparait(), "une carte du Fil")
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.parIdentifiant("hall.lecture").apparait())
    }

    /// Trois colonnes ; un glissé de côté passe à la colonne voisine, un clic ouvre la tuile.
    @MainActor
    func testLeMenuCommunautePasseDeColonneEnColonne() {
        let app = lancer()
        XCTAssertTrue(app.allerAuMenu("Communauté", page: "hall.menu.communaute"))
        for colonne in ["sondage_ouvert", "idee", "annonce"] {
            XCTAssertTrue(app.parIdentifiant("hall.menu.communaute.\(colonne)").apparait(), colonne)
        }
        XCTAssertTrue(descendreJusqua(app.parIdentifiant("hall.menu.communaute.sondage.12")))
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(app.focalise("hall.menu.communaute.idee.3"), "l'idée la plus soutenue, en tête")
        XCUIRemote.shared.press(.select)
        let lecture = app.parIdentifiant("hall.lecture")
        XCTAssertTrue(lecture.apparait())
        XCTAssertEqual(lecture.value as? String, "idee.3")
    }

    /// Parcourir un menu est un geste : tant qu'on y bouge, il reste ; arrêté, l'Accueil revient.
    @MainActor
    func testParcourirUnMenuRetientLInactivite() {
        let inactivite: TimeInterval = 6
        let app = lancer(["-inactivite", "\(Int(inactivite))"])
        XCTAssertTrue(app.allerAuMenu("Fil", page: "hall.menu.fil"))
        let tout = app.parIdentifiant("hall.menu.fil.rubrique.Tout")
        XCTAssertTrue(descendreJusqua(tout))
        // Deux fois l'attente, à glisser d'une pastille à l'autre : le menu reste.
        let debut = Date()
        while Date().timeIntervalSince(debut) < inactivite * 2 {
            XCUIRemote.shared.press(.right)
            XCTAssertTrue(rubriqueFocalisee(app).apparait(), "parcouru, le menu ne cède pas à l'inactivité")
            XCUIRemote.shared.press(.left)
            XCTAssertTrue(tout.attendre("hasFocus == true"))
        }
        // L'Accueil revenu rend le focus à sa première tuile.
        XCTAssertTrue(app.focalise("hall.tuile.alertes"), "arrêté, l'Accueil revient")
    }
}
