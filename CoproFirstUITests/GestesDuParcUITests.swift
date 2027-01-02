// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le conseil tient le parc des badges (#943) : enregistrer, corriger, remettre en stock, exporter ; l'administration
/// supprime. Le corps envoyé se juge dans `SaisieAccesTests` ; ici ce que l'écran offre et ce qu'il montre ensuite,
/// contre l'API simulée, qui applique le corps reçu comme le serveur.
final class GestesDuParcUITests: XCTestCase {
    private static let alix = "cs.badges.porteur.vigik-1"

    @MainActor
    private func ouvrirLeParc(taille: LancementCaptures.Taille? = nil, _ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(taille: taille, arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        app.toucher(app.rubrique(de: "badges"), jusqua: app.elementAcces("cs.acces.ajouter"), essais: 24)
        return app
    }

    /// La feuille d'un accès, une fois tout lu : son code est là.
    @MainActor
    private func corriger(_ acces: String, chez porteur: String, _ app: XCUIApplication) -> XCUIElement {
        let entete = app.elementAcces(porteur)
        XCTAssertTrue(app.amener(entete, essais: 20))
        app.deplier(entete, essais: 20)
        let code = app.elementAcces("cs.acces.code")
        app.toucher(app.elementAcces("cs.badge.\(acces).corriger"), jusqua: code, essais: 20)
        return code
    }

    @MainActor
    private func choisir(
        _ champ: String, _ repere: String, cherche: String, dit nom: String, _ app: XCUIApplication
    ) {
        let recherche = app.elementAcces("\(champ).recherche")
        app.toucher(app.elementAcces(champ), jusqua: recherche, essais: 20)
        app.saisir("\(cherche)\n", dans: recherche)
        app.toucher(app.elementAcces("\(champ).choix.\(repere)"), jusqua: app.elementDisant(champ, nom))
    }

    @MainActor
    func testUnBadgePerduSeDitEtSaNoteSEcrit() throws {
        let app = ouvrirLeParc()
        _ = corriger("vigik-1", chez: Self.alix, app)
        LancementCaptures.capturer("cs-parc-1-corriger")
        XCTAssertFalse(app.elementAcces("cs.acces.type.vigik").exists, "le type ne se corrige pas")
        app.retenir(app.elementAcces("cs.acces.etat.perdu"))
        let note = app.elementAcces("cs.acces.note")
        XCTAssertTrue(app.amener(note, essais: 20), "déjà renseigné : « Commentaire » est ouvert")
        app.saisir("À rapporter au gardien", dans: note)
        LancementCaptures.capturer("cs-parc-2-textes")
        app.toucher(
            app.elementAcces("cs.acces.enregistrer"), jusqua: app.elementDisant("cs.badge.vigik-1", "Perdu"))
        XCTAssertTrue(app.elementDisant("cs.badge.vigik-1", "Pour l’occupant").apparait(), "la note est nommée")
        XCTAssertTrue(app.elementDisant("cs.badge.vigik-1", "À rapporter au gardien").exists, "et se relit")
        XCTAssertTrue(app.elementAcces(Self.alix).label.contains("2 accès"), "il reste à son porteur")
        LancementCaptures.capturer("cs-parc-3-corrige")
    }

    /// Remis en stock, il quitte son porteur, et la liste s'ouvre sur « En stock ».
    @MainActor
    func testRemisEnStockIlQuitteSonPorteur() throws {
        let app = ouvrirLeParc()
        _ = corriger("telecommande-3", chez: Self.alix, app)
        let stock = app.elementAcces("cs.acces.detenteur.stock")
        XCTAssertTrue(app.amener(stock, essais: 20))
        app.retenir(stock)
        XCTAssertTrue(app.elementAcces("cs.acces.lot").disparait(), "en stock : ni lot, ni personne")
        LancementCaptures.capturer("cs-parc-4-en-stock")
        app.toucher(
            app.elementAcces("cs.acces.enregistrer"), jusqua: app.elementAcces("cs.badge.telecommande-3.corriger"))
        XCTAssertTrue(app.elementAcces("cs.badge.telecommande-8").apparait(), "avec l'autre accès du stock")
        XCTAssertFalse(app.elementAcces("cs.badge.vigik-1").exists, "Alix est replié")
    }

    /// Un badge neuf : le lot se cherche par son copropriétaire, la proposition se reprend, le porteur s'ouvre.
    @MainActor
    func testUnBadgeNeufAuLotAvecLaPropositionReprise() throws {
        let app = ouvrirLeParc()
        let code = app.elementAcces("cs.acces.code")
        app.toucher(app.elementAcces("cs.acces.ajouter"), jusqua: code)
        app.saisir("9001", dans: code)
        let lot = app.elementAcces("cs.acces.lot")
        XCTAssertTrue(app.amener(lot, essais: 20))
        XCTAssertTrue(app.elementAcces("cs.acces.detenteur.stock").disparait(), "le stock s'ajoute ailleurs")
        choisir("cs.acces.lot", "31", cherche: "modele", dit: "Logement (lot 31)", app)
        LancementCaptures.capturer("cs-parc-5-lot")

        let reprendre = app.elementAcces("cs.acces.reprendre")
        app.toucher(app.elementAcces("cs.acces.portes"), jusqua: app.elementAcces("cs.acces.porte.bat_b"))
        XCTAssertTrue(app.amener(reprendre, essais: 20), "ce que ses lots justifient")
        XCTAssertFalse(app.elementRetenu("cs.acces.porte.bat_b").exists, "rien ne se coche seul")
        app.toucher(reprendre, jusqua: app.elementRetenu("cs.acces.porte.bat_b"))
        LancementCaptures.capturer("cs-parc-6-proposition")
        app.toucher(
            app.elementAcces("cs.acces.enregistrer"), jusqua: app.elementAcces("cs.badge.vigik-10"))
        LancementCaptures.capturer("cs-parc-7-enregistre")
    }

    /// Un refus se lit dans la feuille, la saisie reste ; l'abandonner se demande.
    @MainActor
    func testUnCodeDejaPrisSeDitEtLAbandonSeDemande() throws {
        let app = ouvrirLeParc()
        let code = app.elementAcces("cs.acces.code")
        app.toucher(app.elementAcces("cs.acces.ajouter"), jusqua: code)
        app.saisir("4521", dans: code)
        XCTAssertTrue(app.amener(app.elementAcces("cs.acces.lot"), essais: 20))
        choisir("cs.acces.lot", "31", cherche: "31", dit: "Logement (lot 31)", app)
        app.toucher(
            app.elementAcces("cs.acces.enregistrer"), jusqua: app.libelleAcces("🏷️ Badge Vigik 4521 déjà enregistré"))
        LancementCaptures.capturer("cs-parc-8-refus")
        let abandonner = app.elementAcces("cs.acces.abandonner")
        app.toucher(app.libelleAcces("Annuler"), jusqua: abandonner)
        app.toucher(abandonner, jusqua: app.elementAcces("cs.acces.ajouter"))
        XCTAssertTrue(app.elementAcces("cs.acces.enregistrer").disparait())
    }

    @MainActor
    func testLAdministrationSeuleSupprime() throws {
        let conseil = ouvrirLeParc()
        XCTAssertTrue(conseil.amener(conseil.elementAcces(Self.alix), essais: 20))
        conseil.deplier(conseil.elementAcces(Self.alix), essais: 20)
        XCTAssertTrue(conseil.elementAcces("cs.badge.vigik-1.corriger").apparait())
        XCTAssertFalse(conseil.elementAcces("cs.badge.vigik-1.supprimer").exists, "le conseil ne supprime pas")

        let app = ouvrirLeParc(["-compte", "administrateur"])
        XCTAssertTrue(app.amener(app.elementAcces(Self.alix), essais: 20))
        app.deplier(app.elementAcces(Self.alix), essais: 20)
        let confirmer = app.elementAcces("cs.acces.supprimer.confirmer")
        app.toucher(app.elementAcces("cs.badge.vigik-1.supprimer"), jusqua: confirmer, essais: 20)
        LancementCaptures.capturer("cs-parc-9-supprimer")
        app.toucherJusquaDisparition(confirmer)
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-1").disparait())
    }

    /// Un parc vide s'ouvre quand même : le premier accès s'y enregistre, ici la télécommande d'un prestataire.
    @MainActor
    func testLePremierAccesDUnParcVide() throws {
        let app = ouvrirLeParc(["-badges-vide"])
        let code = app.elementAcces("cs.acces.code")
        app.toucher(app.elementAcces("cs.acces.ajouter"), jusqua: code)
        app.saisir("TC-0100", dans: code)
        app.retenir(app.elementAcces("cs.acces.type.telecommande"))
        let prestataire = app.elementAcces("cs.acces.detenteur.prestataire")
        XCTAssertTrue(app.amener(prestataire, essais: 20))
        app.retenir(prestataire)
        XCTAssertTrue(app.amener(app.elementAcces("cs.acces.prestataire"), essais: 20))
        choisir("cs.acces.prestataire", "4", cherche: "peinture", dit: "Peinture & Façades Exemple", app)
        app.toucher(
            app.elementAcces("cs.acces.enregistrer"), jusqua: app.elementAcces("cs.badge.telecommande-1"))
    }

    @MainActor
    func testLExportSOuvreDansCoupDOeil() throws {
        let app = ouvrirLeParc()
        app.toucher(
            app.elementAcces("cs.acces.exporter.vigik"), jusqua: app.elementAcces("QLPreviewControllerView"))
    }

    @MainActor
    func testLaFeuilleAuTresGrandTexte() throws {
        let app = ouvrirLeParc(taille: .ax5)
        let code = app.elementAcces("cs.acces.code")
        app.toucher(app.elementAcces("cs.acces.ajouter"), jusqua: code, essais: 24)
        LancementCaptures.capturer("cs-parc-10-tres-grand-texte")
        XCTAssertTrue(app.amener(app.elementAcces("cs.acces.en-main"), essais: 30), "la feuille défile jusqu'au bout")
    }
}
