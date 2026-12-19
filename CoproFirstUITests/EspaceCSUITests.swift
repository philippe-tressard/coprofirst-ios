// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// L'Espace conseil syndical (#15), contre l'API simulée (un compte du conseil) : il
/// s'ouvre depuis « Plus », ses onglets suivent le site, et les trois premiers
/// fonctionnent — approuver un compte, accepter une commande, chercher un badge, ouvrir
/// une fiche de l'annuaire. Recherche par identifiant, jamais par type (`AccesUITests`).
/// Captures et rendus : `LancementCaptures`.
final class EspaceCSUITests: XCTestCase {
    @MainActor
    func testLesTroisOngletsDuConseil() throws {
        let app = LancementCaptures.lancer()
        // Par le chemin de l'appareil : « Plus » sur iPhone, la barre latérale sur iPad (#336).
        let validations = app.elementAcces("onglet.validations")
        app.ouvrirDansPlus("Espace CS", jusqua: validations)

        // Le cadre : les six onglets du site, dans son ordre.
        XCTAssertTrue(validations.apparait(), "la barre d'onglets")
        for id in ["badges", "reporting", "annonces-hall", "annuaire", "courriels"] {
            XCTAssertTrue(app.elementAcces("onglet.\(id)").exists, "l'onglet \(id)")
        }

        // Comptes & accès : approuver un compte, en nouvel arrivant.
        let compte = app.elementAcces("cs.compte.501")
        XCTAssertTrue(compte.apparait(), "la file des comptes")
        XCTAssertTrue(app.elementAcces("cs.compteur.comptes").exists)
        LancementCaptures.capturer("cs-1-comptes-et-acces")
        let nouvelArrivant = app.elementAcces("cs.validation.nouvel-arrivant")
        app.toucher(app.elementAcces("cs.compte.501.approuver"), jusqua: nouvelArrivant)
        XCTAssertTrue(nouvelArrivant.apparait(), "la feuille d'approbation")
        // L'interrupteur, à droite de la ligne : toucher son libellé ne le bascule pas.
        app.basculer(nouvelArrivant)
        LancementCaptures.capturer("cs-2-approuver-nouvel-arrivant")
        app.toucher(app.elementAcces("cs.validation.enregistrer"))
        XCTAssertTrue(compte.disparait(), "le compte quitte la file")
        accepterUneCommande(app)
        chercherUnBadge(app)
        ouvrirLAnnuaire(app)
    }

    /// Une commande : acceptée avec le code du badge remis.
    @MainActor
    private func accepterUneCommande(_ app: XCUIApplication) {
        // Une commande : acceptée avec le code du badge remis.
        let commande = app.elementAcces("cs.commande.71")
        let accepter = app.elementAcces("cs.commande.71.approuver")
        // La ligne n'est créée qu'au défilement : amenée, puis touchée (#264).
        app.amener(accepter)
        app.toucher(accepter)
        // Le champ d'une alerte ne garde pas son identifiant : il se trouve par son indication.
        let codes = app.descendants(matching: .any)
            .matching(NSPredicate(format: "placeholderValue == %@", "4521, 417D5927")).firstMatch
        XCTAssertTrue(codes.apparait(), "les codes remis")
        // L'alerte monte encore : saisir avant que le champ ait le focus échouait en CI
        // (« Neither element nor any descendant has keyboard focus », #264).
        app.toucher(codes)
        XCTAssertTrue(codes.attendre("hasKeyboardFocus == true"), "le curseur attend dans les codes")
        codes.typeText("4521")
        app.toucher(app.descendants(matching: .any)["Accepter"].firstMatch)
        XCTAssertTrue(commande.disparait(), "la commande quitte la file")
    }

    @MainActor
    private func chercherUnBadge(_ app: XCUIApplication) {
        // Badges & télécommandes : les écarts en tête (#3702), puis la recherche filtre, sans accents.
        let recherche = app.elementAcces("cs.badges.recherche")
        app.toucherLOnglet(app.elementAcces("onglet.badges"), jusqua: recherche)
        XCTAssertTrue(recherche.apparait(), "le parc")
        XCTAssertTrue(app.elementAcces("cs.badges.ecarts.vigik").apparait(), "les écarts des badges")
        // Replié à l'ouverture, la liste reste sous les yeux ; il se déplie à la demande.
        app.deplier(app.elementAcces("cs.badges.ecarts.vigik.entete"))
        XCTAssertTrue(app.elementAcces("cs.badges.ecarts.telecommande").apparait(), "au plancher depuis #686")
        LancementCaptures.capturer("cs-3-badges")
        app.toucher(recherche)
        recherche.typeText("alix")
        let badge = app.elementAcces("cs.badge.vigik-1")
        XCTAssertTrue(badge.apparait())
        XCTAssertTrue(badge.label.contains("Exception CS"), "l'exception du conseil, servie au plancher")
        XCTAssertFalse(app.elementAcces("cs.badge.vigik-4").exists, "la recherche filtre")
    }

    @MainActor
    private func ouvrirLAnnuaire(_ app: XCUIApplication) {
        // Annuaire CS & Syndic : les fiches, l'en-tête du conseil en feuille. La recherche des
        // badges a fait défiler leur page, plus longue depuis les écarts des télécommandes au
        // plancher (#686) : la rangée d'onglets restait sous la barre réduite, et la faire glisser
        // touchait la barre. La page remonte d'abord.
        app.swipeDown()
        let conseil = app.elementAcces("cs.annuaire.conseil.0")
        app.toucherLOnglet(app.elementAcces("onglet.annuaire"), jusqua: conseil)
        XCTAssertTrue(conseil.apparait(), "le conseil")
        LancementCaptures.capturer("cs-4-annuaire-conseil")
        app.toucher(
            app.elementAcces("cs.annuaire.conseil.modifier"), jusqua: app.elementAcces("cs.feuille.entete-conseil"))
        XCTAssertTrue(app.elementAcces("cs.feuille.entete-conseil").apparait(), "l'en-tête")
        LancementCaptures.capturer("cs-5-annuaire-entete")
        app.toucher(app.descendants(matching: .any)["Annuler"].firstMatch)
        let syndic = app.elementAcces("cs.annuaire.syndic.0")
        XCTAssertTrue(syndic.apparait(), "le syndic")
        Attente.repeter(auPlus: 8, tantQue: !syndic.isHittable) { app.swipeUp() }
        LancementCaptures.capturer("cs-6-annuaire-syndic")
    }
}
