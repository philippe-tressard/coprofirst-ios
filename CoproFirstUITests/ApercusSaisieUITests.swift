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
        // Amenée, jamais attendue sur place : sur la page courte du pliable ouvert, cette ligne est sous le bord, et
        // la liste ne la construit qu'en défilant (#913).
        XCTAssertTrue(app.amener(modifier), "le Profil, une fois le compte lu")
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
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let ongletAnnuaire = app.elementAcces("onglet.annuaire")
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
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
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
        // Au très grand texte, le champ est remonté hors de l'écran, et le formulaire ne le garde pas.
        XCTAssertTrue(app.amener(prenom), "le prénom, à corriger")
        app.saisir(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "Alix", dans: prenom)
        XCTAssertTrue(app.amener(lie, pourLire: true), "le lien, sous les champs")
        XCTAssertTrue(lie.apparait(), "le prénom corrigé relie l'inscrit, avant l'enregistrement")
        XCTAssertTrue(aucun.disparait(), "relié : la phrase s'efface")
        LancementCaptures.capturer("apercus-4-annuaire-lie")
        let delier = app.elementAcces("cs.feuille.delier")
        XCTAssertTrue(app.amener(delier))
        app.toucher(delier, jusqua: aucun)
        XCTAssertFalse(lie.exists, "délié")
    }

    /// #924 (coprofirst#4414) : la fiche renommée restait liée à l'inscrit d'avant, sans rien en dire.
    func testUneFicheRenommeeDemandeQuoiFaireDeSonLien() throws {
        let app = renommerAlix()
        let lie = app.elementAcces("cs.feuille.inscrit-lie")
        XCTAssertTrue(lie.label.hasSuffix("Alix EXEMPLE"), "le lien enregistré reste, et se nomme — lu : \(lie.label)")
        let revenir = app.alerts.firstMatch.buttons["Revenir à la fiche"]
        app.toucher(app.elementAcces("cs.feuille.membre-conseil"), jusqua: revenir)
        LancementCaptures.capturer("annuaire-lien-1-question")
        app.toucher(revenir)
        XCTAssertTrue(revenir.disparait())
        XCTAssertFalse(app.elementAcces("feuille.avertissement").exists, "rien n'est encore enregistré")
        delierPuisEnregistrer(app)
    }

    /// Le rapprochement n'a pas répondu : l'enregistrement révèle le lien, et la feuille reste ouverte pour le retirer.
    func testUnLienReveleALEnregistrementSeRetireDansLaFeuille() throws {
        let app = renommerAlix(arguments: ["-rapprochement-muet"])
        let revenir = app.alerts.firstMatch.buttons["Revenir à la fiche"]
        app.toucher(app.elementAcces("cs.feuille.membre-conseil"), jusqua: revenir)
        let reste = app.elementAcces("feuille.avertissement")
        app.toucher(revenir, jusqua: reste)
        XCTAssertTrue(reste.label.contains("Alix EXEMPLE"), "à qui la fiche reste liée — lu : \(reste.label)")
        LancementCaptures.capturer("annuaire-lien-2-reste-liee")
        delierPuisEnregistrer(app)
    }

    private func renommerAlix(arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let gestes = app.elementAcces("cs.annuaire.conseil.0.gestes")
        app.toucherLOnglet(app.elementAcces("onglet.annuaire"), jusqua: gestes)
        XCTAssertTrue(app.elementAcces("cs.annuaire.conseil.0.inscrit").apparait(), "la carte nomme l'inscrit lié")
        let prenom = app.elementAcces("cs.feuille.prenom")
        app.choisir(app.elementAcces("cs.annuaire.conseil.0.pencil"), dans: gestes, jusqua: prenom)
        app.saisir(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "Basile", dans: prenom)
        app.saisir(
            String(repeating: XCUIKeyboardKey.delete.rawValue, count: 7) + "Fictif",
            dans: app.elementAcces("cs.feuille.nom"))
        return app
    }

    private func delierPuisEnregistrer(_ app: XCUIApplication) {
        let aucun = app.elementAcces("cs.feuille.aucun-inscrit")
        let delier = app.elementAcces("cs.feuille.delier")
        XCTAssertTrue(app.amener(delier), "« Délier », sous les champs")
        app.toucher(delier, jusqua: aucun)
        XCTAssertEqual(aucun.label, "Aucun inscrit lié")
        let enregistrer = app.elementAcces("cs.feuille.membre-conseil")
        app.toucher(enregistrer)
        XCTAssertTrue(enregistrer.disparait(), "enregistrée, la feuille se ferme")
        XCTAssertTrue(app.elementAcces("cs.annuaire.conseil.0.inscrit").disparait(), "la carte n'a plus de lien")
    }
}
