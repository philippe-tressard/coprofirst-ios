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

        // Le cadre : les quatre rubriques du site, chacune nommée par ses onglets, et ceux de la rubrique ouverte (#905).
        XCTAssertTrue(validations.apparait(), "la barre d'onglets")
        XCTAssertTrue(app.elementAcces("onglet.courriels").exists, "le second onglet d'« À traiter »")
        let rubriques = ["validations.courriels", "fiches.baux.plan-lots", "badges.materiel"]
            + ["reporting.annonces-hall.annuaire"]
        for ids in rubriques {
            XCTAssertTrue(app.elementAcces("rubrique.\(ids)").exists, "la rubrique \(ids)")
        }
        XCTAssertFalse(app.elementAcces("onglet.fiches").exists, "une rubrique fermée ne montre pas ses onglets")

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

    /// (#837) Approuver un compte qui a dit son arrivée : ses réponses se lisent, « Nouvel arrivant » est reprise
    /// et se décoche, un lot de sa société ne se rattache que coché.
    @MainActor
    func testLeConseilApprouveUnCompteQuiADitSonArrivee() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        // Cochée d'avance, la case se voit à l'ouverture, sans défiler : « Approuver » est en haut de la feuille.
        let nouvelArrivant = app.elementAcces("cs.validation.nouvel-arrivant")
        app.toucher(app.elementAcces("cs.compte.501.approuver"), jusqua: nouvelArrivant)
        XCTAssertTrue(nouvelArrivant.attendre("value == '1'"), "« J'emménage » coche la case")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(nouvelArrivant.frame), "visible sans défiler")
        LancementCaptures.capturer("arrivee-4-validation")
        app.basculer(nouvelArrivant)

        completerUneReponse(app)
        XCTAssertTrue(app.amener(nouvelArrivant, essais: 20))
        XCTAssertEqual(nouvelArrivant.value as? String, "0", "compléter ne recoche pas la case décochée")
        let lot = app.elementAcces("arrivee.societe.71")
        XCTAssertTrue(app.amener(lot, essais: 20), "les lots de la société")
        app.retenir(lot)
        LancementCaptures.capturer("arrivee-5-validation-societe")
        // Les lots du nom (#873) sont plus bas dans la feuille, servis dès le plancher : aucun ne se coche seul —
        // vrai que la liste paresseuse ait déjà construit la ligne ou non (#917).
        XCTAssertFalse(app.elementRetenu("lots-du-nom.81").exists, "#873 : aucun lot du nom coché d'avance")
        app.toucher(app.elementAcces("cs.validation.enregistrer"))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS 'Lots de la société rattachés'")).firstMatch.apparait())
        XCTAssertTrue(app.elementAcces("cs.compte.501").disparait(), "le compte quitte la file")
    }

    /// (#873) Le fichier du syndic ne dit que son nom de famille : les lots proposés, aucun coché d'avance, et qui
    /// d'autre porte ce nom. Un aidant, sans question d'arrivée, les a aussi.
    @MainActor
    func testLeConseilConfirmeLesLotsDuNom() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let nouvelArrivant = app.elementAcces("cs.validation.nouvel-arrivant")
        app.toucher(app.elementAcces("cs.compte.501.approuver"), jusqua: nouvelArrivant)
        let lot = app.elementAcces("lots-du-nom.81")
        // Au plus grand texte, vingt glissés s'arrêtent aux lots de la société, juste au-dessus.
        XCTAssertTrue(app.amener(lot, essais: 40), "les lots à ce nom de famille")
        XCTAssertFalse(app.elementRetenu("lots-du-nom.81").exists, "aucun coché d'avance")
        app.retenir(lot)
        XCTAssertTrue(app.amener(app.elementAcces("lots-du-nom.porteurs"), essais: 20), "qui d'autre porte ce nom")
        LancementCaptures.capturer("873-1-validation")
        app.toucher(app.elementAcces("cs.validation.enregistrer"))
        XCTAssertTrue(app.elementAcces("cs.compte.501").disparait(), "le compte quitte la file")

        let aidant = app.elementAcces("cs.compte.503.approuver")
        XCTAssertTrue(app.amener(aidant, essais: 20))
        app.toucher(aidant, jusqua: nouvelArrivant)
        XCTAssertTrue(app.amener(app.elementAcces("lots-du-nom.83"), essais: 20))
        LancementCaptures.capturer("873-2-homonyme")
    }

    /// « Compléter », une feuille posée sur la feuille d'approbation : la réponse enregistrée s'y relit.
    @MainActor
    private func completerUneReponse(_ app: XCUIApplication) {
        let completer = app.elementAcces("arrivee.completer")
        XCTAssertTrue(app.amener(completer, essais: 20), "les réponses, lues")
        app.toucher(completer, jusqua: app.elementAcces("arrivee.enregistrer"))
        let aPlusieurs = app.elementAcces("arrivee.plusieurs.oui")
        XCTAssertTrue(app.amener(aPlusieurs, essais: 20), "« Achat à plusieurs »")
        app.retenir(aPlusieurs)
        app.toucher(app.elementAcces("arrivee.enregistrer"))
        XCTAssertTrue(app.libelleAcces("Achat à plusieurs, Oui").apparait(), "la réponse complétée se relit")
    }

    /// (#840) Les départs se suivent sur le site.
    @MainActor
    func testLesDepartsRenvoientAuSite() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let departs = app.elementAcces("cs.departs.sur-le-site")
        app.amener(departs)
        XCTAssertTrue(departs.apparait())
        LancementCaptures.capturer("cs-3-departs")
    }

    /// (#892) L'accueil partage sur le groupe, case cochée d'avance, sur une résidence qui le sert.
    @MainActor
    func testLAccueilProposeLeGroupeCocheDAvance() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let nouvelArrivant = app.elementAcces("cs.validation.nouvel-arrivant")
        app.toucher(app.elementAcces("cs.compte.501.approuver"), jusqua: nouvelArrivant)
        XCTAssertTrue(nouvelArrivant.attendre("value == '1'"), "« J'emménage » coche la case")
        let groupe = app.elementAcces("cs.validation.groupe")
        XCTAssertTrue(app.amener(groupe, essais: 20))
        XCTAssertEqual(groupe.value as? String, "1", "cochée d'avance")
        LancementCaptures.capturer("cs-2b-accueil-au-groupe")
    }

    /// (#887) Deux locataires sur un même lot : « Même foyer », puis le départ de l'un des deux.
    @MainActor
    func testLeConseilDitSiDeuxLocatairesSontDUnMemeFoyer() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let foyer = app.elementAcces("cs.locataires.compte:22.meme-foyer")
        XCTAssertTrue(app.amener(foyer, essais: 24), "le cas, sous les files")
        LancementCaptures.capturer("cs-locataires-1")
        app.toucher(foyer)
        XCTAssertTrue(foyer.disparait(), "confirmé, il ne demande plus rien")

        let depart = app.elementAcces("cs.locataires.bail:7.depart")
        XCTAssertFalse(depart.exists, "rien tant que son compte attend")
        XCTAssertTrue(app.amener(app.elementAcces("cs.locataires.foyers"), essais: 24), "les mêmes foyers, repliés")
    }

    /// (#887) Le départ se dit avec sa date et les lots rendus.
    @MainActor
    func testLeConseilEnregistreLeDepartDUnDesDeuxLocataires() throws {
        let app = LancementCaptures.lancer()
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let depart = app.elementAcces("cs.locataires.compte:22.depart")
        XCTAssertTrue(app.amener(depart, essais: 24))
        let enregistrer = app.elementAcces("cs.depart.enregistrer")
        app.toucher(depart, jusqua: enregistrer)
        LancementCaptures.capturer("cs-locataires-2-depart")
        app.toucher(enregistrer)
        XCTAssertTrue(depart.disparait(), "le cas réglé quitte la liste")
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
        app.saisir("4521", dans: codes)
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
        app.saisir("alix", dans: recherche)
        let badge = app.elementAcces("cs.badge.vigik-1")
        XCTAssertTrue(badge.apparait())
        XCTAssertTrue(badge.label.contains("Exception CS"), "l'exception du conseil, servie au plancher")
        XCTAssertTrue(app.elementAcces("cs.badges.porteur.vigik-4").disparait(), "la recherche filtre")
    }

    @MainActor
    private func ouvrirLAnnuaire(_ app: XCUIApplication) {
        // Annuaire CS & Syndic : les fiches, l'en-tête du conseil en feuille. La recherche des
        // badges a fait défiler leur page, plus longue depuis les écarts des télécommandes au
        // plancher (#686) : la rangée d'onglets restait sous la barre réduite, et la faire glisser
        // touchait la barre. La page remonte d'abord.
        // #959 : clavier ouvert, le changement de rubrique fait passer les onglets sous la barre (iOS 27.2 ; la CI,
        // sous iOS 26.5, ne le voit peut-être pas). L'essai ferme donc le clavier ; la correction retire ce geste.
        app.fermerParRechercher(app.elementAcces("cs.badges.recherche"))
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
