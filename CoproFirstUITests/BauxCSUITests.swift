// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Baux (#744, coprofirst#3918), contre l'API simulée (un compte du conseil) : le conseil
/// enregistre un arrivant puis termine un bail sans bailleur (#723). Venus de « Mes lots & accès »,
/// où le conseil les tenait avant #744.
final class BauxCSUITests: XCTestCase {
    @MainActor
    private func ouvrirLesBaux(_ arguments: [String] = [], jusqua attendu: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        let validations = app.elementAcces("onglet.validations")
        app.ouvrirDansPlus("Espace CS", jusqua: validations)
        // L'onglet est hors de l'écran, à droite : `toucher` fait glisser la rangée (#183), bien plus longue au
        // très grand texte — dix glissés n'y suffisaient pas (#756).
        app.toucher(app.elementAcces("onglet.baux"), jusqua: app.libelleAcces(attendu), essais: 24)
        return app
    }

    /// La feuille ouverte à mi-hauteur, tirée en haut de l'écran.
    @MainActor
    private func tirerLaFeuille(_ app: XCUIApplication) {
        let poignee = app.buttons["Poignée de feuille"]
        XCTAssertTrue(poignee.apparait(), "la poignée de la feuille")
        poignee.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)))
    }

    /// (#887) Aux Archives, qui s'est suivi sur chaque lot.
    @MainActor
    func testLesArchivesDisentLesLocatairesSuccessifs() throws {
        let app = ouvrirLesBaux(["-contrat", "4.42.0"], jusqua: "Arrivant DU LOT 450")
        app.toucher(app.segmentedControls.buttons.element(boundBy: 1))
        let successifs = app.elementAcces("baux.successifs")
        XCTAssertTrue(app.amener(successifs, essais: 24), "sous les baux terminés")
        app.toucher(successifs, jusqua: app.staticTexts["Cave (lot 26)"])
        LancementCaptures.capturer("cs-baux-successifs")
    }

    @MainActor
    func testLeConseilEnregistreUnArrivantPuisTermineUnBail() throws {
        let app = ouvrirLesBaux(jusqua: "Arrivant DU LOT 450")
        LancementCaptures.capturer("cs-baux-1-tous-les-baux")

        // Une recherche qui cacherait l'arrivant : elle se vide à l'enregistrement.
        let recherche = app.elementAcces("acces.location.recherche")
        app.saisir("introuvable\n", dans: recherche)
        XCTAssertTrue(app.elementAcces("acces.location.vide").apparait())
        let lot = app.elementAcces("arrivant.lot.31")
        app.toucher(app.elementAcces("baux.arrivant.nouveau"), jusqua: lot)
        // La feuille s'ouvre à mi-hauteur : la liste est paresseuse, le locataire n'existe pas encore
        // sous les lots. On la tire vers le haut, comme un doigt, avant de saisir.
        tirerLaFeuille(app)
        app.toucher(lot)
        let nom = app.elementAcces("arrivant.nom")
        app.saisir("Inventé", dans: nom)
        LancementCaptures.capturer("cs-baux-2-nouvel-arrivant")
        app.toucher(app.elementAcces("arrivant.enregistrer"), jusqua: app.libelleAcces("Bail créé"))
        let arrive = app.libelleAcces("INVENTÉ")
        XCTAssertTrue(arrive.apparait(), "le locataire entre, la liste est relue")
        XCTAssertEqual(arrive.value as? String, "déplié", "sa section s'ouvre")

        app.ouvrirLaPersonne(5)
        app.ouvrirLeLot(5)
        let terminer = app.elementAcces("bail.terminer.5")
        app.toucher(terminer, jusqua: app.elementAcces("bail.terminer.confirmer"))
        app.toucher(app.elementAcces("bail.terminer.confirmer"))
        XCTAssertTrue(terminer.disparait(), "le bail terminé n'est plus en cours")
    }

    /// (#832) Une sortie à venir s'annule ; le bouton parti, le bail reste.
    @MainActor
    func testLeConseilAnnuleUneSortieAVenir() throws {
        let app = ouvrirLesBaux(["-avis-durable"], jusqua: "Arrivant DU LOT 450")
        app.ouvrirLaPersonne(4)
        let annuler = app.elementAcces("bail.annulerSortie.4")
        app.toucher(annuler)
        XCTAssertTrue(app.libelleAcces("Sortie annulée").apparait())
        XCTAssertTrue(annuler.disparait(), "plus de sortie à annuler")
        XCTAssertTrue(app.elementAcces("bail.terminer.4").exists, "le bail est resté en cours")
    }

    /// (#754) Les baux d'une personne sans compte font UN bloc, et le conseil confie
    /// puis reprend le badge du lot ; un lot à copropriétaires inscrits se lit sans geste.
    @MainActor
    func testLeConseilConfiePuisReprendUnBadge() throws {
        let app = ouvrirLesBaux(["-avis-durable"], jusqua: "Arrivant DU LOT 450")
        app.ouvrirLaPersonne(5)
        app.ouvrirLeLot(5)
        LancementCaptures.capturer("cs-baux-3-par-personne")

        let transferer = app.elementAcces("bail.acces.transferer")
        app.toucher(app.elementAcces("bail.acces.5"), jusqua: transferer)
        LancementCaptures.capturer("cs-baux-4-acces")
        // Le recommandé est déjà retenu : un seul toucher le confie.
        let tout = app.elementAcces("bail.acces.tout")
        app.toucher(transferer)
        XCTAssertTrue(tout.apparait(), "le badge est chez le locataire")
        XCTAssertTrue(transferer.disparait(), "plus rien à confier")
        app.deplier(app.elementAcces("bail.historique"))
        XCTAssertTrue(app.elementAcces("bail.historique.remis").apparait(), "la remise, à l'écran sans défiler")
        LancementCaptures.capturer("cs-baux-5-historique")

        let confirmer = app.elementAcces("bail.acces.tout.confirmer")
        app.toucher(tout, jusqua: confirmer)
        // Le bouton d'une question part avec elle dès qu'il est touché : resté là, le toucher s'est perdu, et il se
        // rejoue sans risque d'un second envoi (#921 — un seul toucher, « tout » resté 30 s, run 52844863732).
        app.toucherJusquaDisparition(confirmer)
        XCTAssertTrue(tout.disparait(), "plus rien chez le locataire")
        XCTAssertTrue(app.elementAcces("bail.historique.rendu").apparait(), "l'historique ouvert se relit")
        XCTAssertFalse(transferer.exists, "le badge repris n'est pas retenu d'office")
        app.toucher(app.elementAcces("bail.acces.fermer"), jusqua: app.elementAcces("acces.location.lot.6"))
        app.ouvrirLeLot(6)

        let encart = app.libelleAcces("Un copropriétaire est inscrit sur ce lot")
        app.toucher(app.elementAcces("bail.acces.6"), jusqua: encart)
        XCTAssertFalse(app.elementAcces("bail.acces.tout").exists, "le copropriétaire décide")
        LancementCaptures.capturer("cs-baux-6-lecture-seule")
    }

    /// (#760) Le message de bienvenue se publie une fois par personne, puis son bouton disparaît.
    @MainActor
    func testLeConseilAccueilleUneFoisUnLocataire() throws {
        let app = ouvrirLesBaux(["-avis-durable"], jusqua: "Arrivant DU LOT 450")
        app.ouvrirLaPersonne(5)
        let bouton = app.elementAcces("bail.bienvenue.5")
        XCTAssertFalse(app.elementAcces("bail.bienvenue.6").exists, "une personne, un bouton")
        LancementCaptures.capturer("cs-baux-7-bienvenue")

        let publier = app.elementAcces("bail.bienvenue.publier")
        app.toucher(bouton, jusqua: publier)
        XCTAssertTrue(
            app.libelleAcces("Il annonce son nom et son bâtiment").apparait(), "ce qu'il annonce se dit avant")
        XCTAssertEqual(app.elementAcces("bail.bienvenue.groupe").value as? String, "1", "#892 : cochée d'avance")
        LancementCaptures.capturer("cs-baux-8-bienvenue-feuille")
        app.toucher(publier)
        XCTAssertTrue(app.libelleAcces("Message de bienvenue publié").apparait())
        XCTAssertTrue(bouton.disparait(), "il a servi")
    }

    /// (#756) Les badges se lisent sous leur bail, s'y remettent et s'y rendent ; une date
    /// d'entrée que personne ne connaît se dit telle, et se renseigne dans « Corriger ».
    @MainActor
    func testLesBadgesEtLaDateInconnueSousLeurBail() throws {
        let app = ouvrirLesBaux(["-avis-durable"], jusqua: "Arrivant DU LOT 450")
        app.ouvrirLaPersonne(5)
        app.ouvrirLeLot(5)
        XCTAssertTrue(app.elementAcces("bail.badges.5").apparait(), "les badges du bail, sans ouvrir la feuille")
        let remettre = app.elementAcces("bail.badge.5.telecommande-41.remettre")
        let rendre = app.elementAcces("bail.badge.5.telecommande-41.rendre")
        LancementCaptures.capturer("cs-baux-9-badges")
        app.toucher(remettre, jusqua: rendre)
        LancementCaptures.capturer("cs-baux-9-badge-remis")
        XCTAssertTrue(app.libelleAcces("TC-4501 remis au locataire").apparait())
        app.toucher(rendre, jusqua: remettre)
        XCTAssertTrue(app.libelleAcces("TC-4501 rendu au bailleur").apparait())

        app.ouvrirLeLot(6)
        app.toucher(app.elementAcces("bail.corriger.6"), jusqua: app.elementAcces("bail.nom"), essais: 24)
        // Au très grand texte, la date est sous le bas de la feuille, dans une liste paresseuse.
        let entree = app.elementAcces("bail.entree")
        if !entree.sonde() { tirerLaFeuille(app) }
        XCTAssertTrue(app.amener(entree, essais: 10) { entree.isHittable }, "la date d'entrée")
        XCTAssertFalse(app.elementAcces("bail.entree.date").exists, "le jour de la saisie ne se préremplit pas")
        LancementCaptures.capturer("cs-baux-10-corriger-sans-date")
        app.basculer(entree)
        XCTAssertTrue(app.elementAcces("bail.entree.date").apparait())
        LancementCaptures.capturer("cs-baux-11-corriger-avec-date")
    }

    /// (#767) Un historique resté ouvert se relit quand un badge bouge ; les baux supprimés sont aux Archives.
    @MainActor
    func testLeConseilRelitLHistoriqueDUnBail() throws {
        let app = ouvrirLesBaux(["-avis-durable"], jusqua: "Arrivant DU LOT 450")
        app.ouvrirLaPersonne(5)
        app.ouvrirLeLot(5)
        let historique = app.elementAcces("bail.gestes.5")
        XCTAssertTrue(app.amener(historique))
        app.deplier(historique)
        XCTAssertTrue(app.elementAcces("bail.gestes.5.vide").apparait(), "aucun geste encore")
        app.toucher(
            app.elementAcces("bail.badge.5.telecommande-41.remettre"),
            jusqua: app.elementAcces("bail.badge.5.telecommande-41.rendre"))
        XCTAssertTrue(app.elementDisant("bail.geste", "TC-4501 : remis au locataire").apparait(), "relu, ouvert")
        LancementCaptures.capturer("cs-baux-12-historique")

        let supprimes = app.elementAcces("baux.supprimes")
        XCTAssertFalse(supprimes.exists, "aux Archives seulement")
        // Remontées sous la barre du haut, jamais dessous : le toucher y partait sur la barre, sans effet.
        let archives = app.libelleAcces("📁 Archives")
        app.amener(archives)
        XCTAssertTrue(app.amener(archives, sous: app.navigationBars.firstMatch), "le choix des Archives")
        app.toucher(archives, jusqua: supprimes)
        app.deplier(supprimes)
        XCTAssertTrue(app.elementDisant("bail.geste", "Bail supprimé").apparait())
        LancementCaptures.capturer("cs-baux-13-supprimes")
    }

}
