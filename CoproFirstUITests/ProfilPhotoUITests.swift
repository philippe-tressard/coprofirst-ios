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
}
