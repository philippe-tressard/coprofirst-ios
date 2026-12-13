// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La TV à la télécommande (#582), au simulateur Apple TV, sur le serveur simulé : le focus passe
/// de tuile en tuile dans les quatre sens, un clic ouvre la tuile en plein écran, Retour la
/// referme, le carrousel avance au bord, Réglages porte « Désappairer » et « À propos ». Le défilement et l'inactivité se
/// prouvent sans horloge (`LectureTVTests`).
final class TelecommandeUITests: XCTestCase {
    @MainActor
    private func lancer(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-hall", "fil", "-sans-cadence"] + arguments
        app.launch()
        return app
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifiant: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifiant).firstMatch
    }

    /// La tuile qui a le focus, attendue par son identifiant.
    @MainActor
    private func focalisee(_ app: XCUIApplication, _ tuile: String) -> Bool {
        element(app, "hall.tuile.\(tuile)").attendre("hasFocus == true")
    }

    /// Le focus suit les flèches : à droite dans la rangée du haut, en bas vers la communauté, puis
    /// le carrousel ; à gauche et en haut, il revient.
    @MainActor
    func testLeFocusPasseDeTuileEnTuileDansLesQuatreSens() {
        let app = lancer()
        XCTAssertTrue(focalisee(app, "alertes"), "le focus part de la première tuile")
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(focalisee(app, "urgence.ticket_ouvert:41"))
        XCUIRemote.shared.press(.left)
        XCTAssertTrue(focalisee(app, "alertes"))
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(focalisee(app, "sondage.12"), "la rangée de la communauté")
        XCUIRemote.shared.press(.down)
        let carte = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND hasFocus == true", "hall.tuile.carte.")
        ).firstMatch
        XCTAssertTrue(carte.apparait(), "une carte du carrousel")
        XCUIRemote.shared.press(.up)
        XCTAssertTrue(focalisee(app, "sondage.12"))
    }

    /// Au bord droit du carrousel, un glissé fait entrer la carte suivante : sa position avance.
    @MainActor
    func testAuBordLeCarrouselAvanceDUneCarte() {
        let app = lancer()
        XCTAssertTrue(focalisee(app, "alertes"))
        XCUIRemote.shared.press(.down)
        XCUIRemote.shared.press(.down)
        let position = element(app, "hall.carrousel.position")
        XCTAssertTrue(position.apparait())
        let avant = position.label
        // Quatre cartes : trois glissés mènent au bord, le quatrième fait avancer la rangée.
        for _ in 0..<4 { XCUIRemote.shared.press(.right) }
        XCTAssertTrue(position.attendre("label != '\(avant)'"), avant)
    }

    /// Un clic ouvre la tuile en plein écran, avec son QR code ; Retour la referme et rend le focus
    /// à la tuile.
    @MainActor
    func testUnClicOuvreLaTuileEtRetourLaReferme() {
        let app = lancer()
        XCTAssertTrue(focalisee(app, "alertes"))
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(focalisee(app, "urgence.ticket_ouvert:41"))
        XCUIRemote.shared.press(.select)
        let lecture = element(app, "hall.lecture")
        XCTAssertTrue(lecture.apparait())
        XCTAssertEqual(lecture.value as? String, "urgence.ticket_ouvert:41")
        XCTAssertTrue(element(app, "hall.lecture.etat").exists)
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(lecture.disparait())
        XCTAssertTrue(focalisee(app, "urgence.ticket_ouvert:41"))
    }

    /// Lecture/Pause arrête le défilement, et l'état le dit — sur l'urgence, que ses photos
    /// rendent plus haute que l'écran (des épinglés courts tiennent sans défiler : « Tout est lu »).
    @MainActor
    func testLecturePauseArreteLeDefilement() {
        let app = lancer(["-ouvrir", "urgence.ticket_ouvert:41"])
        let etat = element(app, "hall.lecture.etat")
        XCTAssertTrue(etat.apparait())
        XCUIRemote.shared.press(.playPause)
        XCTAssertTrue(etat.attendre("label CONTAINS 'En pause'"), etat.label)
    }

    /// Réglages, dans la barre du haut : « À propos » et « Désappairer », confirmé.
    @MainActor
    func testReglagesPorteAProposEtDesappairer() {
        let app = lancer()
        XCTAssertTrue(focalisee(app, "alertes"))
        XCUIRemote.shared.press(.up)
        XCUIRemote.shared.press(.right)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(element(app, "hall.reglages").apparait())
        XCTAssertTrue(element(app, "hall.a-propos").apparait())
        let desappairer = element(app, "hall.desappairer")
        XCTAssertTrue(desappairer.apparait())
        // Le clic sur l'onglet porte déjà le focus dans la page, ou le laisse à la barre : on
        // glisse vers le bas jusqu'à « Désappairer », sans supposer d'où il part.
        var glisses = 0
        while glisses < 3, !desappairer.attendre("hasFocus == true", pendant: Attente.sonde) {
            XCUIRemote.shared.press(.down)
            glisses += 1
        }
        XCTAssertTrue(desappairer.attendre("hasFocus == true"))
        XCUIRemote.shared.press(.select)
        // Le dialogue est du système : son bouton se trouve par son identifiant, ou son libellé.
        let confirmer = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ OR label == %@", "hall.desappairer.confirmer", "Désappairer")
        ).firstMatch
        XCTAssertTrue(confirmer.apparait())
    }
}
