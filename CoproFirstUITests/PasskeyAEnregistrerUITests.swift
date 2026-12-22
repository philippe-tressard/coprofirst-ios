// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// L'administrateur sans passkey (#742), contre l'API simulée (`-compte passkey-a-enregistrer`) :
/// la résidence n'ouvre que sa porte ; le site simulé enregistre la passkey, et sa fermeture
/// relit le compte, qui ouvre la résidence. Safari n'est pas piloté : sous l'API simulée, la
/// page du site est simulée (`SiteSimuleDeLaPasskey`).
final class PasskeyAEnregistrerUITests: XCTestCase {
    @MainActor
    func testLaPasskeyEnregistreeSurLeSiteOuvreLaResidence() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "passkey-a-enregistrer"])
        let ouvrir = app.elementAcces("passkey.ouvrirLeSite")
        XCTAssertTrue(ouvrir.apparait(), "« Enregistrer votre passkey », seule")
        XCTAssertEqual(app.elementAcces("passkey.titre").label, "Enregistrer votre passkey")
        let residence = app.elementAcces("pastille.residence")
        XCTAssertFalse(residence.sonde(), "la résidence ne s'ouvre pas encore")
        XCTAssertTrue(app.elementAcces("residence.deconnecter").exists, "la déconnexion reste offerte")
        LancementCaptures.capturer("passkey-a-enregistrer")

        let enregistrer = app.elementAcces("passkey.siteSimule.enregistrer")
        app.toucher(ouvrir, jusqua: enregistrer)
        app.toucher(enregistrer)
        XCTAssertTrue(residence.apparait(), "la page fermée, le compte relu : la résidence s'ouvre")
        XCTAssertFalse(ouvrir.exists, "la porte s'est levée")
    }

    /// Le titre se lit en entier au plus grand texte : dans le contenu, comme la porte du mot de
    /// passe (#411), aucun titre dans la barre.
    @MainActor
    func testLeTitreSeLitEnEntierAuPlusGrandTexte() throws {
        let app = LancementCaptures.lancer(taille: .ax5, arguments: ["-compte", "passkey-a-enregistrer"])
        let titre = app.elementAcces("passkey.titre")
        XCTAssertTrue(titre.apparait())
        XCTAssertEqual(titre.label, "Enregistrer votre passkey")
        XCTAssertLessThanOrEqual(titre.frame.maxX, app.windows.firstMatch.frame.maxX, "le titre tient dans la largeur")
        XCTAssertTrue(app.elementAcces("passkey.ouvrirLeSite").exists)
        LancementCaptures.capturer("passkey-a-enregistrer-ax5")
    }
}
