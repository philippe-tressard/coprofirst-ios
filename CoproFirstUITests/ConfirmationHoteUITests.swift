// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La confirmation d'un hôte jamais vu, avant le premier mot de passe (#82), contre
/// l'API simulée : `tilleuls.example.com` sert la preuve, `imitation.example.com` non.
final class ConfirmationHoteUITests: XCTestCase {
    @MainActor
    func testUnHoteJamaisVuSeConfirmeAvantLeMotDePasse() throws {
        let app = LancementCaptures.lancer(ecran: "connexion")
        Self.saisirIdentifiants(app)

        let hote = app.elementAcces("confirmationHote.hote")
        XCTAssertTrue(hote.apparait(), "l'écran de confirmation s'ouvre")
        XCTAssertEqual(hote.label, "tilleuls.example.com", "l'hôte en entier")
        XCTAssertFalse(app.buttons["faceid.plusTard"].exists, "rien ne s'est ouvert : le mot de passe attend")
        XCTAssertTrue(app.elementAcces("confirmationHote.reconnue").apparait(), "la preuve lue")
        LancementCaptures.capturer("confirmation-hote-1-reconnue")

        Self.confirmer(app, jusqua: app.buttons["faceid.plusTard"])
    }

    @MainActor
    func testSansPreuveUnSecondAccordEstDemande() throws {
        // Depuis l'accueil : le champ de la résidence est vide, l'adresse s'y tape entière.
        let app = LancementCaptures.lancer(ecran: "accueil")
        app.toucher(app.elementAcces("accueil.entrer"), jusqua: app.elementAcces("connexion.residence"))
        let residence = app.elementAcces("connexion.residence")
        XCTAssertTrue(residence.apparait())
        app.saisir("imitation.example.com", dans: residence)
        XCTAssertTrue(app.staticTexts["Résidence Les Tilleuls"].apparait(), "l'imitation répond")
        Self.saisirIdentifiants(app)

        XCTAssertTrue(
            app.elementAcces("confirmationHote.avertissement").apparait(), "l'avertissement en clair")
        XCTAssertEqual(app.elementAcces("confirmationHote.hote").label, "imitation.example.com")
        XCTAssertTrue(Self.etat(app, "confirmationHote.confirmer", actif: false), "un seul accord ne suffit pas")
        LancementCaptures.capturer("confirmation-hote-2-avertissement")

        // Un interrupteur ne se touche pas sans attendre sa valeur : `toucher` le refuse sans
        // toucher (#468) — le refus est attendu, l'accord reste à donner.
        let secondAccord = app.elementAcces("confirmationHote.secondAccord")
        XCTExpectFailure("toucher refuse un interrupteur (#468)") { app.toucher(secondAccord) }
        XCTAssertEqual(secondAccord.value as? String, "0", "refusé, le toucher n'a rien basculé")
        // Le libellé donne l'accord, comme l'interrupteur — au grand texte, l'écran défile jusqu'à lui.
        app.basculer(secondAccord, auLibelle: true)
        XCTAssertTrue(Self.etat(app, "confirmationHote.confirmer", actif: true), "le second accord ouvre la connexion")
        LancementCaptures.capturer("confirmation-hote-3-second-accord")
        Self.confirmer(app, jusqua: app.buttons["faceid.plusTard"])
    }

    @MainActor
    func testAnnulerNEnvoieRien() throws {
        let app = LancementCaptures.lancer(ecran: "connexion")
        Self.saisirIdentifiants(app)
        let annuler = app.elementAcces("confirmationHote.annuler")
        XCTAssertTrue(annuler.apparait())
        app.toucher(annuler)
        XCTAssertTrue(app.elementAcces("connexion.valider").apparait(), "retour à la connexion")
        XCTAssertFalse(app.buttons["faceid.plusTard"].sonde(), "rien ne s'est ouvert")
    }

    /// « Se connecter », touché jusqu'à la confirmation de l'hôte (#788) : le 24/12/2026 (PR #782, iPad),
    /// le bouton visible touché, la feuille n'est pas venue en 30 s ; cause non établie. Le rejeu est sûr : devant
    /// un hôte jamais vu, la garde ouvre la feuille et rien n'est envoyé (#82). Qu'UN toucher suffise se
    /// prouve dans `ConnexionUITests.testUnSeulToucherSurSeConnecterOuvreLaResidence` (#47), jamais ici.
    @MainActor
    static func valider(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let bouton = app.buttons["connexion.valider"]
        XCTAssertTrue(
            bouton.attendre("isEnabled == true"), "la saisie complète rend le bouton actif", file: file, line: line)
        app.toucher(bouton, jusqua: app.elementAcces("confirmationHote.confirmer"), file: file, line: line)
    }

    /// « Me connecter à cette adresse », une fois la preuve lue — pour les tests qui
    /// passent par une première connexion. Touché jusqu'à ce que la connexion montre ensuite
    /// (#762) : perdu sous charge, le toucher laissait la feuille ouverte. Le rejeu est sûr, il
    /// s'arrête dès que la feuille est partie.
    @MainActor
    static func confirmer(
        _ app: XCUIApplication, jusqua effet: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            etat(app, "confirmationHote.confirmer", actif: true), "la preuve est lue", file: file, line: line)
        app.toucher(app.elementAcces("confirmationHote.confirmer"), jusqua: effet, file: file, line: line)
    }

    /// L'état d'un bouton. Un conteneur qui porte l'identifiant est toujours actif : seul
    /// l'élément INACTIF fait foi — présent, le bouton est inactif ; disparu, il est actif.
    @MainActor
    static func etat(_ app: XCUIApplication, _ identifiant: String, actif: Bool) -> Bool {
        let inactif = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", identifiant)).firstMatch
        guard actif else { return inactif.apparait() }
        XCTAssertTrue(
            app.elementAcces(identifiant).apparait(),
            "\(identifiant) absent — arbre à l'échec :\n\(app.debugDescription)")
        return inactif.disparait()
    }

    /// Le courriel et le mot de passe, validés — aussi pour un lien (`LiensUITests`, #18).
    @MainActor
    static func saisirIdentifiants(_ app: XCUIApplication) {
        let email = app.elementAcces("connexion.email")
        XCTAssertTrue(email.apparait())
        app.saisir("resident@example.com\n", dans: email)
        app.saisirAuFocus("secret\n", dans: app.elementAcces("connexion.motDePasse"))
    }
}
