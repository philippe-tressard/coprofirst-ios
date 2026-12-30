// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Profil › la photo (#893). Le sélecteur du système ne se pilote pas : `-photo-choisie` le
/// remplace par une image dessinée ; ce qu'il rend de vrai se juge en unitaire (`PhotoDeProfilTests`).
final class ProfilPhotoUITests: XCTestCase {
    @MainActor
    private func ouvrirLaFeuille(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: ["-compte", "resident", "-photo-choisie"] + arguments)
        app.ouvrirLeProfil()
        let choisir = app.elementAcces("profil.photo.choisir")
        XCTAssertTrue(app.amener(choisir), "le geste de la photo")
        XCTAssertEqual(choisir.label, "Ajouter une photo")
        LancementCaptures.capturer("photo-1-profil-sans")
        app.toucher(choisir, jusqua: app.elementAcces("profil.photo.apercu"))
        return app
    }

    @MainActor
    func testLaPhotoChoisieSEnvoieEtLeProfilLaMontre() throws {
        let app = ouvrirLaFeuille(["-avis-durable"])
        LancementCaptures.capturer("photo-2-feuille")
        app.toucher(app.elementAcces("profil.photo.enregistrer"))
        XCTAssertTrue(app.libelleAcces("Photo de profil mise à jour").apparait())
        let choisir = app.elementAcces("profil.photo.choisir")
        XCTAssertTrue(choisir.attendre("label == 'Changer la photo'"), "le compte est relu")
        LancementCaptures.capturer("photo-3-profil-avec")
    }

    @MainActor
    func testUnRefusSeDitDansLaFeuilleQuiGardeLaPhoto() throws {
        let app = ouvrirLaFeuille(["-photo-refusee"])
        app.toucher(app.elementAcces("profil.photo.enregistrer"))
        XCTAssertTrue(app.libelleAcces("Image trop grande").apparait(), "la phrase du serveur")
        XCTAssertTrue(app.elementAcces("profil.photo.apercu").exists)
        LancementCaptures.capturer("photo-4-refus")
    }

    @MainActor
    func testAnnulerPendantLEnvoiLAbandonne() throws {
        let app = ouvrirLaFeuille(["-delai-photo", "60000"])
        app.toucher(app.elementAcces("profil.photo.enregistrer"))
        XCTAssertTrue(app.libelleAcces("Envoi…").apparait())
        LancementCaptures.capturer("photo-5-envoi")
        app.toucherJusquaDisparition(app.libelleAcces("Annuler"))
        XCTAssertTrue(app.elementAcces("profil.photo.apercu").disparait())
        XCTAssertEqual(app.elementAcces("profil.photo.choisir").label, "Ajouter une photo")
    }

    /// Un compte qui a déjà sa photo, sur le Profil, la rangée de la photo à l'écran.
    @MainActor
    private func ouvrirAvecUnePhoto(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: ["-compte", "resident", "-photo-presente"] + arguments)
        app.ouvrirLeProfil()
        let choisir = app.elementAcces("profil.photo.choisir")
        XCTAssertTrue(app.amener(choisir), "le geste de la photo")
        XCTAssertEqual(choisir.label, "Changer la photo")
        return app
    }

    @MainActor
    func testRetirerLaPhotoRendLesInitiales() throws {
        let app = ouvrirAvecUnePhoto(["-contrat", "4.45.0", "-avis-durable"])
        let retirer = app.elementAcces("profil.photo.retirer")
        XCTAssertTrue(app.amener(retirer), "le geste du retrait")
        LancementCaptures.capturer("photo-6-retirer")
        app.toucher(retirer)
        XCTAssertTrue(app.libelleAcces("Photo de profil retirée").apparait())
        XCTAssertTrue(retirer.disparait(), "plus de photo, plus rien à retirer")
        XCTAssertEqual(app.elementAcces("profil.photo.choisir").label, "Ajouter une photo")
        LancementCaptures.capturer("photo-7-retiree")
    }

    @MainActor
    func testUnRetraitRefuseDitSaPhraseEtGardeLaPhoto() throws {
        let app = ouvrirAvecUnePhoto(["-contrat", "4.45.0", "-photo-refusee", "-avis-durable"])
        let retirer = app.elementAcces("profil.photo.retirer")
        XCTAssertTrue(app.amener(retirer), "le geste du retrait")
        app.toucher(retirer)
        XCTAssertTrue(app.libelleAcces("La photo n'a pas pu être retirée.").apparait(), "la phrase du serveur")
        XCTAssertEqual(app.elementAcces("profil.photo.choisir").label, "Changer la photo")
        XCTAssertTrue(retirer.exists)
    }

    @MainActor
    func testUneResidencePlusAncienneNOffrePasLeRetrait() throws {
        let app = ouvrirAvecUnePhoto(["-contrat", "4.44.0"])
        // Cherchée en défilant : une rangée sous le bord n'existe pas encore, même offerte.
        XCTAssertFalse(app.amener(app.elementAcces("profil.photo.retirer"), essais: 2), "pas de retrait offert")
    }
}
