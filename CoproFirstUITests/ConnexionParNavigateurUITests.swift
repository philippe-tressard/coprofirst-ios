// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La connexion par le navigateur (#804), contre l'API simulée : la page du site n'est pas
/// ouverte, l'appareil simulé dit ce que la personne en fait (`-passkey`). La résidence est
/// hors des domaines de l'app (`-passkey-par-navigateur`). Captures : `LancementCaptures`.
final class ConnexionParNavigateurUITests: XCTestCase {
    @MainActor
    private static func lancer(contrat: String = "4.20.0", _ arguments: [String] = []) -> XCUIApplication {
        LancementCaptures.lancer(
            ecran: "connexion",
            arguments: ["-passkey", "reussie", "-passkey-par-navigateur", "-contrat", contrat] + arguments)
    }

    /// Un hôte jamais vu se confirme AVANT que sa page s'ouvre ; l'accord donné, le geste
    /// reprend seul.
    @MainActor
    func testLHoteSeConfirmePuisLaPasskeyOuvreLaResidence() throws {
        let app = Self.lancer()
        let passkey = app.elementAcces("connexion.passkey")
        XCTAssertTrue(passkey.apparait(), "le même bouton que la voie native")
        app.toucher(passkey, jusqua: app.elementAcces("confirmationHote.confirmer"))
        let annonce = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Votre passkey va être demandée")
        ).firstMatch
        XCTAssertTrue(annonce.apparait(), "la feuille parle de la passkey, pas d'un mot de passe")
        XCTAssertEqual(app.elementAcces("confirmationHote.hote").label, "tilleuls.example.com")
        LancementCaptures.capturer("navigateur-1-confirmation")
        ConfirmationHoteUITests.confirmer(app, jusqua: app.elementAcces("faceid.plusTard"))
    }

    /// Une résidence qui sert les passkeys, pas encore ce parcours : l'app le dit, sans bouton.
    @MainActor
    func testUneResidenceTropAncienneLeDit() throws {
        let app = Self.lancer(contrat: "4.19.0")
        XCTAssertTrue(app.elementAcces("connexion.passkey.voie").apparait(), "la phrase")
        XCTAssertFalse(app.elementAcces("connexion.passkey").exists, "aucun bouton")
        LancementCaptures.capturer("navigateur-2-residence-ancienne")
    }

    /// Ouverte par un second nom : l'app propose l'adresse déclarée, qui offre alors la passkey.
    @MainActor
    func testUnSecondNomMeneALAdressePrincipale() throws {
        let app = Self.lancer(["-adresse-declaree", "https://principale.example.com"])
        let passer = app.elementAcces("connexion.passkey.passerA")
        XCTAssertTrue(passer.apparait())
        XCTAssertFalse(app.elementAcces("connexion.passkey").exists, "aucun bouton à cette adresse")
        LancementCaptures.capturer("navigateur-3-second-nom")
        app.toucher(passer, jusqua: app.elementAcces("connexion.passkey"))
        XCTAssertEqual(app.elementAcces("connexion.residence").value as? String, "principale.example.com")
    }
}
