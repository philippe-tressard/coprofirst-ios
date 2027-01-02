// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Mes lots & accès » (#13), sur l'API simulée : chaque onglet s'ouvre, et les
/// gestes d'accès aboutissent. Chaque étape joint sa capture (gardée dans le
/// résultat du test : ce sont les captures de la PR).
///
/// ⚠️ Un élément se cherche par son IDENTIFIANT ou son libellé, jamais par son type
/// (`app.buttons`, `app.links`…) : le type d'accessibilité diffère d'une version
/// d'iOS à l'autre (poste en iOS 27, CI en iOS 26 — leçon de #12).
///
/// ⚠️ Aucune attente n'a son propre délai : toutes rendent la main dès que l'état est
/// là, au plus tard au plafond commun (`Attente.plafond`, #123). Et l'avis qui suit un
/// geste (« Accès enregistré ») dure 4 s dans l'app : il se lit sous `-avis-durable`,
/// qui le garde à l'écran — sur le runner, deux requêtes d'accessibilité expirées
/// d'affilée (57,8 s) l'ont laissé repartir avant d'être lu (run 43060065387). La
/// preuve du geste reste l'état durable qui le suit : l'accès perdu ne se signale
/// plus, le code déclaré est dans la liste relue.
final class AccesUITests: XCTestCase {
    @MainActor
    func ouvrirAcces(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        let barre = app.tabBars.firstMatch
        XCTAssertTrue(barre.apparait())
        // Jusqu'au titre de la page : nu, ce toucher s'est perdu sur un simulateur froid, premier
        // test du lot, et la page d'avant est restée 30 s (main 2934e91, run 46680666897).
        app.toucher(barre.buttons["Accès"], jusqua: app.navigationBars["Mes lots & accès"])
        return app
    }

    @MainActor
    func testLesQuatreOngletsSOuvrent() throws {
        let app = ouvrirAcces()
        XCTAssertTrue(app.libelleAcces("Escalier A").apparait(), "la carte du lot")
        app.capturerAcces("acces-1-mes-lots", dans: self)

        app.toucher(app.elementAcces("acces.lot.417"))
        XCTAssertTrue(app.libelleAcces("Sous-sol A").apparait(), "le lot choisi s'affiche")
        XCTAssertTrue(app.libelleAcces("Local à vélos").exists, "son nom courant (#761)")
        XCTAssertTrue(app.libelleAcces("Remise").exists, "la désignation du règlement")
        app.capturerAcces("acces-1-nom-courant", dans: self)

        // Un toucher d'onglet perdu sous charge se reprend, déclaré (#183).
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))  // les badges détenus
        app.capturerAcces("acces-2-badges", dans: self)

        app.toucher(app.elementAcces("onglet.telecommandes"), jusqua: app.libelleAcces("TC-2048"))  // les détenues
        app.capturerAcces("acces-3-telecommandes", dans: self)

        // Le compte simulé est copropriétaire résident, avec des baux terminés : la gestion
        // locative lui est ouverte, pour SES baux (le conseil n'y lit plus ceux de la résidence, #744).
        // L'onglet est hors de l'écran, à droite : `toucher` fait glisser la rangée (#183).
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.libelleAcces("Locataire DU LOT 31"))  // un bail
        app.capturerAcces("acces-4-gestion-locative", dans: self)
        app.toucher(app.libelleAcces("📁 Archives"))
        XCTAssertTrue(app.libelleAcces("Ancien locataire DU LOT 31").apparait(), "les archives")
    }

    /// La rangée d'onglets va jusqu'aux bords de l'écran : ce qui s'en voit dans la marge répond au doigt, et au
    /// repos le premier onglet reste en retrait, comme le contenu (#888).
    @MainActor
    func testUnOngletSeToucheDansLaMarge() throws {
        let app = ouvrirAcces()
        let premier = app.elementAcces("onglet.lots")
        XCTAssertTrue(premier.apparait())
        XCTAssertEqual(premier.frame.minX, 20, accuracy: 1, "aligné sur le contenu au repos")
        let choisi = app.elementAcces("onglet.telecommandes")
        app.toucherAuBord(choisi, jusqua: app.elementRetenu("onglet.telecommandes"))
        app.immobile(choisi)
        // Et au toucher aussi, la retenue se lit en entier : juste avant le fondu de 28 points, des onglets la
        // suivant. Plus loin, la rangée aurait défilé de trop.
        XCTAssertEqual(choisi.frame.maxX, app.windows.firstMatch.frame.maxX - 28, accuracy: 1, "\(choisi.frame)")
    }

    /// De même sur la rangée des lots, qui s'arrête à sa place : la retenue s'y rangeait sous le fondu (#888).
    @MainActor
    func testUnLotToucheSeLitEnEntier() throws {
        let app = ouvrirAcces()
        let choisi = app.elementAcces("acces.lot.417")
        app.toucher(choisi, jusqua: app.elementRetenu("acces.lot.417"))
        app.immobile(choisi)
        // La place de la rangée finit à 20 points du bord, le fondu 28 points avant.
        XCTAssertEqual(choisi.frame.maxX, app.windows.firstMatch.frame.maxX - 48, accuracy: 1, "\(choisi.frame)")
    }

    /// Au très grand texte, un lot plus large que l'écran passe à la ligne dans sa place (#912), et s'ouvre sur son
    /// début, en retrait comme le reste (#888).
    @MainActor
    func testAuTresGrandTexteUnLotSePlieEtSOuvreSurSonDebut() throws {
        let app = LancementCaptures.lancer(
            taille: .ax5, arguments: ["-lien", "https://tilleuls.example.com/mon-lot"])
        let lot = app.elementAcces("acces.lot.15")
        XCTAssertTrue(lot.apparait())
        XCTAssertLessThanOrEqual(lot.frame.maxX, app.windows.firstMatch.frame.maxX - 20, "il tient dans sa place")
        let onglet = app.elementAcces("onglet.lots")
        XCTAssertEqual(lot.frame.minX, onglet.frame.minX, accuracy: 1, "\(lot.frame)")
        XCTAssertGreaterThan(lot.frame.height, onglet.frame.height * 1.5, "sur plusieurs lignes, pas réduit")
    }

    @MainActor
    func testMaFicheSeLitSansAVerifierNiLienEtSExporte() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.fiche"), jusqua: app.elementAcces("fiche.titre"))
        let pied = app.elementDisant("fiche.pied", "document personnel")
        XCTAssertTrue(pied.apparait(), "le pied n'est pas celui du conseil")
        XCTAssertFalse(app.libelleAcces("À vérifier").sonde(), "ce que le conseil se dit ne s'y lit pas")
        let liens = NSPredicate(format: "identifier BEGINSWITH %@", "fiche.lien.")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(liens).firstMatch.exists,
            "ni fiche d'un lot, ni fiche d'une autre personne")
        app.capturerAcces("acces-5-ma-fiche", dans: self)
        app.toucher(app.elementAcces("mafiche.exporter"), jusqua: app.elementAcces("QLPreviewControllerView"))
    }

    /// Le seul lien de « Ma fiche » : ses dossiers, poussés dans la pile de la page (#792).
    @MainActor
    func testUnDossierDeMaFicheSOuvre() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.fiche"), jusqua: app.elementAcces("fiche.titre"))
        app.toucher(app.elementAcces("fiche.dossier.41"), jusqua: app.elementAcces("affaire.partager"))
    }

    @MainActor
    func testSignalerPerduPuisDeclarer() throws {
        let app = ouvrirAcces()
        let perdu = app.elementAcces("acces.perdu.12")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: perdu)
        app.toucher(perdu)
        app.toucher(app.elementAcces("acces.perdu.confirmer"))
        XCTAssertTrue(app.libelleAcces("Signalement enregistré").apparait())
        XCTAssertFalse(app.elementAcces("acces.perdu.12").exists, "un accès perdu ne se signale plus")

        app.toucher(app.elementAcces("acces.gestes"))
        app.toucher(app.elementAcces("acces.geste.declarer"))
        // Touché jusqu'au focus : sans lui, la saisie a échoué sous charge (PR #595, run 49110147492).
        let code = app.elementAcces("acces.declarer.code")
        app.saisir("TC-7777", dans: code)
        app.capturerAcces("acces-5-declarer", dans: self)
        // Jusqu'à son effet (#685) : parti sans effet, l'avis jamais lu (PR #645, run 49776136511).
        app.toucher(app.elementAcces("acces.feuille.enregistrer"), jusqua: app.libelleAcces("Accès enregistré"))
        // La liste est relue : le code déclaré y paraît (sur la PR #332, ce toucher s'est perdu, #183).
        app.toucher(app.elementAcces("onglet.telecommandes"), jusqua: app.libelleAcces("TC-7777"))
    }

    @MainActor
    func testNouvelAccesNeProposeQueSesLots() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))
        app.toucher(app.elementAcces("acces.gestes"))
        app.toucher(app.elementAcces("acces.geste.demander"))
        XCTAssertTrue(app.navigationBars["Nouvelle demande d'accès"].apparait())
        // Un lot et un motif sont exigés : sans eux, « Enregistrer » est grisé (#908, `DemandesDeBadgeUITests`).
        app.toucher(app.elementAcces("acces.demande.lot"))
        XCTAssertTrue(app.libelleAcces("Bât. A / Logement 21 (lot 15)").apparait())
        XCTAssertTrue(app.libelleAcces("Bât. B / Place 5 & 6 (lot 450)").exists)
        app.toucher(app.libelleAcces("Bât. A / Logement 21 (lot 15)"))
        // Le titre se lit en tête de la feuille (#911) : le motif est sous le pli.
        let motif = app.elementAcces("acces.demande.raison.vol")
        app.amener(motif)
        app.retenir(motif)
        app.capturerAcces("acces-6-nouvel-acces", dans: self)
        let avis = app.libelleAcces("Demande envoyée au conseil syndical")
        app.toucher(app.elementAcces("acces.feuille.enregistrer"), jusqua: avis)
        // Le garde-fou de `-avis-durable` : passé les 4 s de l'app, l'avis est toujours là.
        // Sans lui, les avis de ces tests se liraient de nouveau contre la montre.
        XCTAssertTrue(avis.demeure(6), "sous -avis-durable, l'avis ne se retire pas")
    }

    /// « ↩ Tout récupérer » (#722), au compte d'un copropriétaire bailleur : l'accès confié au locataire du bail 3 quitte la vue par locataire
    /// SANS changer d'onglet — la liste relue remplace celle que l'écran gardait.
    @MainActor
    func testToutRecupererVideLaVueParLocataire() throws {
        let app = ouvrirAcces(["-compte", "bailleur"])
        let recuperer = app.elementAcces("acces.recuperer.3")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))
        app.toucher(recuperer, jusqua: app.elementAcces("acces.recuperer.confirmer"))
        app.toucher(app.elementAcces("acces.recuperer.confirmer"))
        XCTAssertTrue(recuperer.disparait(), "plus rien n'est confié à ce locataire : le bouton s'efface")
        XCTAssertTrue(app.libelleAcces("A4F21C07").exists, "les autres accès restent là")
    }

    /// Le bailleur (#770) reprend un badge sous son bail, « 🪄 Auto » le remet, et la feuille
    /// « 🔑 Accès » montre ceux de tous ses lots, qu'un filtre cache sans les décocher.
    @MainActor
    func testLeBailleurReprendEtRemetUnBadgeSousSonBail() throws {
        let app = ouvrirAcces(["-compte", "bailleur"])
        let rendre = app.elementAcces("bail.badge.3.vigik-14.rendre")
        let remettre = app.elementAcces("bail.badge.3.vigik-14.remettre")
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.elementAcces("acces.location.personne.3"))
        app.ouvrirLaPersonne(3)
        XCTAssertTrue(rendre.apparait(), "les badges sous son lot, seul et ouvert")
        LancementCaptures.capturer("acces-location-badges")
        // Des envois et un interrupteur : touchés une fois, jamais rejoués.
        app.toucher(rendre)
        XCTAssertTrue(remettre.apparait(), "revenu au bailleur")
        XCTAssertTrue(app.libelleAcces("A4F21C09 rendu au bailleur").apparait())
        app.toucher(app.elementAcces("bail.auto.3"))
        XCTAssertTrue(rendre.apparait(), "de nouveau chez le locataire")
        XCTAssertTrue(app.libelleAcces("1 accès affecté automatiquement").apparait(), "ce que le serveur a remis")

        let logement = app.elementAcces("bail.acces.lot.15")
        app.toucher(app.elementAcces("bail.acces.3"), jusqua: logement)
        LancementCaptures.capturer("acces-location-feuille")
        app.toucher(app.elementAcces("bail.acces.vigik-11"))
        XCTAssertTrue(app.elementAcces("bail.acces.transferer").apparait(), "un badge retenu")
        app.retenir(app.elementAcces("bail.acces.lot.450"))
        XCTAssertTrue(app.elementAcces("bail.acces.vigik-11").disparait(), "caché par le filtre")
        XCTAssertTrue(app.amener(app.elementAcces("bail.acces.telecommande-21")), "celui du lot retenu")
        XCTAssertTrue(app.elementAcces("bail.acces.transferer").exists, "toujours retenu")
        LancementCaptures.capturer("acces-location-filtre")

        let tout = app.elementAcces("bail.acces.tout")
        let confirmer = app.elementAcces("bail.acces.tout.confirmer")
        XCTAssertTrue(app.amener(tout), "sous la liste, au très grand texte")
        app.toucher(tout, jusqua: confirmer)
        app.toucher(confirmer)
        XCTAssertTrue(tout.disparait(), "la feuille se relit : plus rien chez le locataire")
        app.toucher(app.elementAcces("bail.acces.fermer"), jusqua: remettre)
        XCTAssertFalse(rendre.exists, "la carte aussi s'est relue")
    }

    /// Le bailleur (#767) lit sous chaque bail ce qui s'y est fait, et les baux supprimés aux
    /// Archives.
    @MainActor
    func testLeBailleurLitLHistoriqueDeSesBaux() throws {
        let app = ouvrirAcces(["-compte", "bailleur"])
        let historique = app.elementAcces("bail.gestes.3")
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.elementAcces("acces.location.personne.3"))
        app.ouvrirLaPersonne(3)
        XCTAssertFalse(app.elementAcces("bail.historique").exists, "un seul historique sous un bail")
        XCTAssertFalse(app.elementAcces("bail.geste").exists, "replié")
        app.deplier(historique)
        XCTAssertTrue(app.elementDisant("bail.geste", "Date d'entrée : 01/08/2025").apparait(), "ses précisions")
        app.capturerAcces("acces-location-historique", dans: self)
        let supprimes = app.elementAcces("baux.supprimes")
        XCTAssertFalse(supprimes.exists, "aux Archives seulement")
        app.toucher(app.libelleAcces("📁 Archives"), jusqua: supprimes)
        app.deplier(supprimes)
        XCTAssertTrue(app.elementDisant("bail.geste", "Bail supprimé").apparait())
        app.capturerAcces("acces-location-supprimes", dans: self)
    }

    /// Un badge du lot confié à une personne extérieure, puis repris (#720, coprofirst#3777).
    @MainActor
    func testConfierUnBadgePuisLeReprendre() throws {
        let app = ouvrirAcces()
        let confier = app.elementAcces("acces.confier.11")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: confier)
        XCTAssertTrue(app.elementAcces("acces.personne.12").apparait(), "la personne qui a le badge 12 en main")
        XCTAssertFalse(app.elementAcces("acces.confier.13").exists, "un badge perdu ne se confie pas")
        app.capturerAcces("acces-7-personne-exterieure", dans: self)

        let fonction = app.elementAcces("acces.personne.fonction")
        app.toucher(confier, jusqua: fonction)
        let enregistrer = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND isEnabled == false", "acces.personne.enregistrer")
        ).firstMatch
        XCTAssertTrue(enregistrer.exists, "sans fonction ni nom, rien ne part")
        app.saisir("Proche", dans: fonction)
        let nom = app.elementAcces("acces.personne.nom")
        app.saisir("Sacha EXEMPLE", dans: nom)
        app.capturerAcces("acces-8-confier", dans: self)
        app.toucher(app.elementAcces("acces.personne.enregistrer"), jusqua: app.libelleAcces("Badge confié"))
        // La mention est un conteneur (`.contain`) : son nom se lit dans ses descendants.
        let nommee = app.elementAcces("acces.personne.11").descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Sacha EXEMPLE")).firstMatch
        XCTAssertTrue(nommee.apparait(), "la liste relue la nomme")

        let reprendre = app.elementAcces("acces.reprendre.11")
        app.toucher(reprendre, jusqua: app.elementAcces("acces.reprendre.confirmer"))
        app.toucher(app.elementAcces("acces.reprendre.confirmer"))
        XCTAssertTrue(app.elementAcces("acces.personne.11").disparait(), "reprise : sa fiche s'efface")
        XCTAssertTrue(app.elementAcces("acces.confier.11").apparait(), "le badge se confie de nouveau")
    }

    /// La fiche d'avant une vente, que le compte ne lit pas (#850) : « Confier » au lieu de
    /// « Modifier la personne », « Reprendre » gardé, et la saisie s'ouvre vierge.
    @MainActor
    func testUneFicheMasqueeSeConfieSurUneSaisieVierge() throws {
        let app = ouvrirAcces()
        let lue = app.elementAcces("acces.confier.12")
        app.toucher(app.elementAcces("onglet.badges"), jusqua: lue)
        XCTAssertTrue(lue.label.contains("Modifier la personne"), "une fiche lue se corrige : \(lue.label)")

        let confier = app.elementAcces("acces.confier.22")
        app.toucher(app.elementAcces("onglet.telecommandes"), jusqua: confier)
        XCTAssertEqual(confier.label, "Confier")
        XCTAssertTrue(app.elementAcces("acces.reprendre.22").exists, "elle se reprend")
        app.capturerAcces("acces-9-personne-masquee", dans: self)

        app.toucher(confier, jusqua: app.elementAcces("acces.personne.fonction"))
        let enregistrer = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND isEnabled == false", "acces.personne.enregistrer")
        ).firstMatch
        XCTAssertTrue(enregistrer.exists, "vierge : le libellé servi n'est pas repris")
        app.capturerAcces("acces-10-confier-masquee", dans: self)
    }

    /// Sous un badge : son lot, « Modifié le … » et la note du conseil pour l'occupant ; « Chez le
    /// locataire » sur le badge remis, au copropriétaire (coprofirst#3849). Une note de blancs ne se
    /// montre pas.
    @MainActor
    func testLaNoteDuConseilEtLaDateSousLeBadge() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))
        XCTAssertTrue(app.elementDisant("acces.note.11", "Note du conseil syndical").apparait(), "la note")
        XCTAssertTrue(app.elementDisant("acces.note.11", "local vélos").exists)
        XCTAssertTrue(app.elementDisant("acces.modifie.11", "17/12/2026").exists, "la date, à Paris")
        XCTAssertTrue(app.elementDisant("acces.lotDe.11", "Logement 21 (lot 15)").exists, "le lot")
        XCTAssertTrue(app.elementAcces("acces.locataire.14").exists, "remis au locataire")
        XCTAssertFalse(app.elementAcces("acces.note.14").exists, "une note de blancs")
        XCTAssertFalse(app.elementAcces("acces.locataire.11").exists)
        app.capturerAcces("acces-badges-note-du-conseil", dans: self)
    }

    /// Le locataire ne lit pas « Chez le locataire » sur ses badges : tous le sont (`montrerRemise`).
    @MainActor
    func testLeLocataireNeLitPasChezLeLocataire() throws {
        let app = ouvrirAcces(["-compte", "locataire"])
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))
        XCTAssertTrue(app.elementAcces("acces.note.11").apparait())
        XCTAssertFalse(app.elementAcces("acces.locataire.14").exists)
    }
}

/// Les lots loués du locataire (#767) : une carte par propriétaire, en lecture.
extension AccesUITests {
    @MainActor
    func testLeLocataireLitTousSesLotsLoues() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "locataire"])
        app.toucher(app.tabBars.firstMatch.buttons["Accès"], jusqua: app.elementAcces("bail.gestes.3"))
        LancementCaptures.capturer("acces-locataire-1-lots-loues")
        XCTAssertTrue(app.libelleAcces("Sacha EXEMPLE").exists, "son propriétaire")
        XCTAssertFalse(app.elementAcces("bail.acces.3").exists, "le locataire lit ses badges, sans geste (#770)")
        XCTAssertFalse(app.elementAcces("bail.auto.3").exists)
        let historique = app.elementAcces("bail.gestes.3")
        app.deplier(historique)
        XCTAssertTrue(app.elementDisant("bail.geste", "Bail corrigé").apparait())
        LancementCaptures.capturer("acces-locataire-2-historique")

        let sansCompte = app.libelleAcces("Propriétaire sans compte")
        XCTAssertTrue(app.amener(sansCompte), "la carte d'un propriétaire sans compte")
        LancementCaptures.capturer("acces-locataire-3-sans-compte")
        let vide = app.elementAcces("bail.gestes.8")
        XCTAssertTrue(app.amener(vide))
        app.deplier(vide)
        XCTAssertTrue(app.elementAcces("bail.gestes.8.vide").apparait(), "aucun geste se dit")

        let archives = app.elementAcces("acces.locations.archives")
        XCTAssertTrue(app.amener(archives))
        XCTAssertFalse(app.elementAcces("bail.gestes.2").exists, "le bail terminé, replié")
        app.deplier(archives)
        XCTAssertTrue(app.elementAcces("bail.gestes.2").apparait())
        XCTAssertFalse(app.elementAcces("baux.supprimes").exists, "aucun bail supprimé : rien ne se dit")
        LancementCaptures.capturer("acces-locataire-4-archives")
    }
}

/// « Mes lots & accès » est l'écran de chacun pour SES lots : aucun lien vers les baux de la résidence,
/// même au conseil administrateur (#793, coprofirst#4032). Son chemin : `AdminUITests` et l'Espace CS.
extension AccesUITests {
    @MainActor
    func testMesLotsNOffreAucunLienVersLesBauxDeLaResidence() throws {
        let app = ouvrirAcces(["-compte", "administrateur"])
        let lien = app.libelleAcces("Tous les baux")
        XCTAssertTrue(app.libelleAcces("Escalier A").apparait(), "la carte du lot")
        XCTAssertFalse(lien.sonde(), "aucun lien sur Mes lots")
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.libelleAcces("Locataire DU LOT 31"))
        XCTAssertFalse(lien.sonde(), "aucun lien sur Gestion locative")
    }
}

/// La recherche des tests d'interface de #13 (Accès, Prestataires) : par identifiant
/// ou par libellé, quel que soit le type de l'élément.
extension XCUIApplication {
    func elementAcces(_ identifiant: String) -> XCUIElement {
        let element = descendants(matching: .any).matching(identifier: identifiant).firstMatch
        element.identifiantCherche = identifiant
        return element
    }

    /// L'élément de cet identifiant, RETENU (`isSelected`) : une carte ouverte à côté, une
    /// entrée de la barre latérale, une catégorie choisie — l'effet d'un toucher qui choisit.
    func elementRetenu(_ identifiant: String) -> XCUIElement {
        descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isSelected == true", identifiant)).firstMatch
    }

    /// Le premier élément dont le libellé COMMENCE par ce texte (une carte réunit
    /// souvent plusieurs textes en un seul libellé).
    func libelleAcces(_ debut: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", debut)).firstMatch
    }

    /// Un élément de cet identifiant qui DIT `texte`, dans son libellé ou sa valeur — à
    /// attendre par `apparait()` ou à lire par `sonde()`. Tous les éléments de
    /// l'identifiant sont lus : il peut être porté par un conteneur muet (#11).
    func elementDisant(_ identifiant: String, _ texte: String) -> XCUIElement {
        let predicat = NSPredicate(
            format: "identifier == %@ AND (label CONTAINS %@ OR value CONTAINS %@)", identifiant, texte, texte)
        return descendants(matching: .any).matching(predicat).firstMatch
    }

    /// « Plus », puis l'entrée de ce libellé JUSQU'À `effet`, ce que la page ouverte montre
    /// d'abord : un toucher de navigation perdu se reprend, déclaré, tant que la ligne est là
    /// (`toucher(_:jusqua:)`, #183). Aux grandes tailles, la ligne est sous le pli : la liste ne
    /// la crée qu'au défilement. Sur iPad en plein écran, la barre latérale, où « Plus » n'existe pas (#221) ; sur
    /// l'iPhone pliable ouvert, l'intercalaire du carnet (#913).
    @MainActor
    func ouvrirDansPlus(_ libelle: String, jusqua effet: XCUIElement) {
        if UIDevice.current.userInterfaceIdiom == .pad {
            let entree = descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH 'barre.' AND label BEGINSWITH %@", libelle))
                .firstMatch
            XCTAssertTrue(entree.apparait(), "« \(libelle) » dans la barre latérale")
            return toucher(entree, jusqua: effet)
        }
        // L'un des deux arrive avec la résidence : une seule attente, le chemin ordinaire n'en paie pas une de plus.
        let intercalaire = NSPredicate(format: "identifier BEGINSWITH 'carnet.' AND label BEGINSWITH %@", libelle)
        let lUnDesDeux = descendants(matching: .any).matching(
            NSCompoundPredicate(orPredicateWithSubpredicates: [intercalaire, NSPredicate(format: "label == 'Plus'")]))
        XCTAssertTrue(lUnDesDeux.firstMatch.apparait(), "« Plus », ou l'intercalaire « \(libelle) »")
        if lUnDesDeux.firstMatch.identifier.hasPrefix("carnet.") {
            return toucher(lUnDesDeux.matching(intercalaire).firstMatch, jusqua: effet)
        }
        let plus = descendants(matching: .any)["Plus"].firstMatch
        // Jusqu'au titre de la page Plus : nu, un toucher perdu sur un simulateur froid laissait
        // la page d'avant, et `amener` cherchait l'entrée vingt défilements durant (#478, PR #493).
        toucher(plus, jusqua: navigationBars["Plus"])
        let entree = libelleAcces(libelle)
        XCTAssertTrue(amener(entree), "« \(libelle) » dans Plus")
        // Touchée par son IDENTIFIANT (« plus.espace-cs ») : le libellé, lui, se retrouve sur la
        // page ouverte (son titre) — la reprise la croyait encore là et touchait ce titre (#183).
        let ligne = entree.identifier.isEmpty ? entree : elementAcces(entree.identifier)
        toucher(ligne, jusqua: effet)
    }

    /// Le Profil, par le chemin de l'appareil — la seule voie des tests qui partent du Profil
    /// (#336). Jusqu'à son titre : un toucher perdu se reprend (#183).
    @MainActor
    func ouvrirLeProfil() {
        ouvrirDansPlus("Profil", jusqua: navigationBars["Profil"])
    }

    @MainActor
    func capturerAcces(_ nom: String, dans test: XCTestCase) {
        let piece = XCTAttachment(screenshot: screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        test.add(piece)
    }
}
