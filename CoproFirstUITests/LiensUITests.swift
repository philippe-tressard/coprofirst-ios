// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Un lien universel reçu au lancement (`-lien`, #18), par la porte qu'empruntent aussi
/// les notifications (#17) — contre l'API simulée. Captures : `LancementCaptures`.
final class LiensUITests: XCTestCase {
    /// Le lien d'un courriel « nouvelle réponse » : l'affaire, dans l'onglet Affaires.
    @MainActor
    func testUnLienOuvreLAffaireDansSonOnglet() throws {
        let app = LancementCaptures.lancer(arguments: ["-lien", "https://tilleuls.example.com/tickets/41#msg-502"])
        XCTAssertTrue(app.attendreDetailAffaire("A-0041"))
        LancementCaptures.capturer("lien-1-affaire")
        // Le retour mène à la liste des affaires : l'affaire est dans SON onglet.
        app.navigationBars["A-0041"].buttons.firstMatch.tap()
        XCTAssertTrue(app.elementAcces("affaires.carte.A-0041").apparait())
    }

    /// Une résidence jamais vue : la connexion, son adresse pré-remplie — et le mot de passe
    /// ne part qu'après la confirmation de l'hôte, toujours demandée pour un lien (#82).
    @MainActor
    func testUnHoteJamaisVuOuvreLaConnexionPuisLaConfirmation() throws {
        let app = LancementCaptures.lancer(arguments: ["-lien", "https://imitation.example.com/tickets/3"])
        let prerempli = NSPredicate(
            format: "identifier == %@ AND value == %@", "connexion.residence", "imitation.example.com")
        let champ = app.descendants(matching: .any).matching(prerempli).firstMatch
        XCTAssertTrue(champ.apparait())
        XCTAssertFalse(app.navigationBars["A-0003"].exists)
        LancementCaptures.capturer("lien-2-hote-inconnu")
        ConfirmationHoteUITests.saisirIdentifiants(app)
        let hote = app.elementAcces("confirmationHote.hote")
        XCTAssertTrue(hote.apparait(), "un lien ne dispense pas de la confirmation")
        XCTAssertEqual(hote.label, "imitation.example.com")
        XCTAssertFalse(app.buttons["faceid.plusTard"].exists, "rien n'est parti")
    }

    /// Le QR code d'une étiquette (#926), app fermée et session gardée : le compte se lit, puis la fiche
    /// s'ouvre dépliée, dans le bandeau de son type.
    @MainActor
    func testLEtiquetteDUnMaterielOuvreSaFicheAppFermee() throws {
        let app = LancementCaptures.lancer(
            ecran: "retour", arguments: ["-lien", "https://tilleuls.example.com/espace-cs/materiel#objet-3"])
        XCTAssertTrue(app.elementAcces("materiel.objet.3.corriger").apparait(), "dépliée : ses gestes sont là")
        XCTAssertFalse(app.elementAcces("materiel.objet.1").exists, "les clés restent pliées")
        LancementCaptures.capturer("lien-3-etiquette")
    }

    /// Hors du conseil, la même étiquette : le Fil, et l'app dit pourquoi.
    @MainActor
    func testLEtiquetteScanneeHorsDuConseilLeDit() throws {
        let app = LancementCaptures.lancer(
            ecran: "retour",
            arguments: ["-compte", "resident", "-lien", "https://tilleuls.example.com/espace-cs/materiel#objet-3"])
        XCTAssertTrue(app.libelleAcces("Cet élément n'est plus disponible").apparait())
        LancementCaptures.capturer("lien-4-etiquette-hors-conseil")
    }
}
