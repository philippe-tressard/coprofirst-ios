// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Prénom NOM » d'une saisie, rendu par le serveur (#135), contre l'API simulée — qui
/// sert une réponse fixe (`FixturesApercus`) : le Profil l'ouvre sur le nom servi avec le
/// compte, sans le redemander ; une fiche neuve de l'annuaire du conseil le dit dès la
/// frappe. « Qui la lira » et le lieu : `SaisieAffaireUITests`, `DelegationsCSUITests`.
/// Recherche par identifiant, jamais par type (`AccesUITests`).
@MainActor
final class ApercusSaisieUITests: XCTestCase {
    func testLeProfilSOuvreSurLeNomServiPuisSuitLaFrappe() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        let modifier = app.elementAcces("profil.modifierIdentite")
        XCTAssertTrue(modifier.apparait(), "le Profil, une fois le compte lu")
        Attente.repeter(auPlus: 6, tantQue: !modifier.isHittable) { app.swipeUp() }
        // Deux rouges distincts (#788, run 51702908685) : la feuille restée fermée se dit ici, l'arbre au
        // journal ; ouverte SANS le nom, à la ligne d'après.
        let titre = app.elementAcces("profil.identite.titre")
        app.toucher(modifier, jusqua: titre)
        let nom = app.elementAcces("profil.identite.nom-affiche")
        XCTAssertTrue(
            app.elementDisant("profil.identite.nom-affiche", "Résident EXEMPLE").apparait(),
            "la feuille est ouverte, sans le nom servi avec le compte, d'emblée — lu : "
                + (nom.exists ? "« \(nom.label) »" : "aucune ligne « Nom affiché »"))
        // #411 : le titre dans le contenu, entier — la barre le tronquait en « Informations… ».
        XCTAssertEqual(titre.label, "Informations personnelles", "le titre de la feuille, entier")
        XCTAssertFalse(app.navigationBars.staticTexts["Informations personnelles"].exists, "aucun titre dans la barre")
        let prenom = app.elementAcces("profil.identite.prenom")
        app.saisir("e", dans: prenom)
        XCTAssertTrue(
            app.elementDisant("profil.identite.nom-affiche", "Camille EXEMPLE").apparait(),
            "la saisie changée, le nom que le serveur en rend")
        LancementCaptures.capturer("apercus-2-profil")
    }

    func testUneFicheNeuveDeLAnnuaireSeNommeParLeServeur() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.annuaire"))
        let ongletAnnuaire = app.elementAcces("onglet.annuaire")
        XCTAssertTrue(ongletAnnuaire.apparait(), "la barre d'onglets")
        let ajouter = app.elementAcces("cs.annuaire.conseil.ajouter")
        app.toucherLOnglet(ongletAnnuaire, jusqua: ajouter)
        XCTAssertTrue(ajouter.apparait(), "le conseil")
        Attente.repeter(auPlus: 8, tantQue: !ajouter.isHittable) { app.swipeUp() }
        let prenom = app.elementAcces("cs.feuille.prenom")
        app.toucher(ajouter, jusqua: prenom)
        app.saisir("Camille", dans: prenom)
        let nom = app.elementAcces("cs.feuille.nom")
        app.saisir("Exemple", dans: nom)
        XCTAssertTrue(
            app.elementDisant("cs.feuille.nom-affiche", "Camille EXEMPLE").apparait(),
            "le nom affiché, rendu par le serveur")
        LancementCaptures.capturer("apercus-3-annuaire")
    }

    /// #907 (coprofirst#4368) : la fiche se relie au seul inscrit de ce prénom ET de ce nom, avant l'enregistrement.
    /// Alix Exemple est l'inscrit de l'API simulée ; Basile porte le même nom, et n'est pas lui.
    func testUneFicheSeRelieParLePrenomEtLeNom() throws {
        let app = LancementCaptures.lancer(arguments: ["-contrat", "4.48.0"])
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.annuaire"))
        let ajouter = app.elementAcces("cs.annuaire.conseil.ajouter")
        app.toucherLOnglet(app.elementAcces("onglet.annuaire"), jusqua: ajouter)
        Attente.repeter(auPlus: 8, tantQue: !ajouter.isHittable) { app.swipeUp() }
        let prenom = app.elementAcces("cs.feuille.prenom")
        app.toucher(ajouter, jusqua: prenom)
        app.saisir("Basile", dans: prenom)
        app.saisir("Exemple", dans: app.elementAcces("cs.feuille.nom"))
        let aucun = app.elementAcces("cs.feuille.aucun-inscrit")
        let lie = app.elementAcces("cs.feuille.inscrit-lie")
        XCTAssertTrue(aucun.apparait(), "un autre prénom du même nom : le serveur a répondu, aucun inscrit")
        XCTAssertTrue(
            app.amener(app.elementAcces("cs.feuille.logement"), pourLire: true), "le logement, lui, se lit au nom")
        XCTAssertTrue(lie.disparait(), "aucun lien pour un parent")
        app.saisir(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "Alix", dans: prenom)
        XCTAssertTrue(lie.apparait(), "le prénom corrigé relie l'inscrit, avant l'enregistrement")
        XCTAssertTrue(aucun.disparait(), "relié : la phrase s'efface")
        LancementCaptures.capturer("apercus-4-annuaire-lie")
        app.toucher(app.elementAcces("cs.feuille.delier"), jusqua: aucun)
        XCTAssertFalse(lie.exists, "délié")
    }
}
