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
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil", "-avis-durable"] + arguments
        app.launch()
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
        XCTAssertTrue(app.libelleAcces("Caractéristiques").apparait(), "la carte du lot")
        app.capturerAcces("acces-1-mes-lots", dans: self)

        app.toucher(app.elementAcces("acces.lot.417"))
        XCTAssertTrue(app.libelleAcces("Sous-sol A").apparait(), "le lot choisi s'affiche")

        // Un toucher d'onglet perdu sous charge se reprend, déclaré (#183).
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))  // les badges détenus
        app.capturerAcces("acces-2-badges", dans: self)

        app.toucher(app.elementAcces("onglet.telecommandes"), jusqua: app.libelleAcces("TC-2048"))  // les détenues
        app.capturerAcces("acces-3-telecommandes", dans: self)

        // Le compte simulé est au conseil syndical : la gestion locative lui est ouverte.
        // L'onglet est hors de l'écran, à droite : `toucher` fait glisser la rangée (#183).
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.libelleAcces("Locataire DU LOT 31"))  // un bail
        app.capturerAcces("acces-4-gestion-locative", dans: self)
        app.toucher(app.libelleAcces("📁 Archives"))
        XCTAssertTrue(app.libelleAcces("Ancien locataire DU LOT 31").apparait(), "les archives")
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
        app.toucher(code)
        code.typeText("TC-7777")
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
        // Un lot est exigé : la feuille le dit, et reste ouverte.
        app.toucher(app.elementAcces("acces.feuille.enregistrer"), jusqua: app.libelleAcces("Sélectionnez un lot"))
        app.toucher(app.elementAcces("acces.demande.lot"))
        XCTAssertTrue(app.libelleAcces("Lot 15").apparait())
        XCTAssertTrue(app.libelleAcces("Lot 450").exists)
        app.toucher(app.libelleAcces("Lot 15"))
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

    /// Un badge du lot confié à une personne extérieure, puis repris (#720, coprofirst#3777) : la
    /// résidence sert le contrat 3.18.0 (`-contrat`), la porte de la route y est ouverte.
    @MainActor
    func testConfierUnBadgePuisLeReprendre() throws {
        let app = ouvrirAcces(["-contrat", "3.18.0"])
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
        app.toucher(fonction)
        fonction.typeText("Proche")
        let nom = app.elementAcces("acces.personne.nom")
        app.toucher(nom)
        nom.typeText("Sacha EXEMPLE")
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

    /// Une résidence qui ne sert pas le contrat 3.18.0 : ni personne, ni geste (#720).
    @MainActor
    func testSousLaPorteNiPersonneNiGeste() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.badges"), jusqua: app.libelleAcces("A4F21C07"))
        XCTAssertTrue(app.elementAcces("acces.perdu.11").apparait())
        XCTAssertFalse(app.elementAcces("acces.personne.12").exists)
        XCTAssertFalse(app.elementAcces("acces.confier.11").exists)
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
        XCTAssertTrue(app.elementDisant("acces.lotDe.11", "Logement 15").exists, "le lot")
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

/// Le conseil enregistre un arrivant, puis termine un bail sans bailleur (#723, coprofirst#3778) : la
/// résidence sert le contrat 3.19.0 (`-contrat`) ; au-dessous, le geste ne s'offre pas.
extension AccesUITests {
    @MainActor
    func testLeConseilEnregistreUnArrivantPuisTermineUnBail() throws {
        let app = ouvrirAcces(["-contrat", "3.19.0"])
        let nouveau = app.elementAcces("acces.arrivant.nouveau")
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.libelleAcces("Arrivant DU LOT 450"))
        app.capturerAcces("acces-9-baux-du-conseil", dans: self)

        let lot = app.elementAcces("arrivant.lot.31")
        app.toucher(nouveau, jusqua: lot)
        // La feuille s'ouvre à mi-hauteur : la liste est paresseuse, le locataire n'existe pas encore
        // sous les lots. On la tire vers le haut, comme un doigt, avant de saisir.
        let poignee = app.buttons["Poignée de feuille"]
        XCTAssertTrue(poignee.apparait(), "la poignée de la feuille")
        poignee.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)))
        app.toucher(lot)
        let nom = app.elementAcces("arrivant.nom")
        app.toucher(nom)
        nom.typeText("Inventé")
        app.capturerAcces("acces-10-nouvel-arrivant", dans: self)
        app.toucher(app.elementAcces("arrivant.enregistrer"), jusqua: app.libelleAcces("Bail créé"))
        XCTAssertTrue(app.libelleAcces("INVENTÉ").apparait(), "le locataire entre, la liste est relue")

        let terminer = app.elementAcces("bail.terminer.5")
        app.toucher(terminer, jusqua: app.elementAcces("bail.terminer.confirmer"))
        app.toucher(app.elementAcces("bail.terminer.confirmer"))
        XCTAssertTrue(terminer.disparait(), "le bail terminé n'est plus en cours")
    }

    @MainActor
    func testSousLaPorteLeConseilNEnregistrePasDArrivant() throws {
        let app = ouvrirAcces()
        app.toucher(app.elementAcces("onglet.location"), jusqua: app.libelleAcces("Locataire DU LOT 31"))
        XCTAssertFalse(app.elementAcces("acces.arrivant.nouveau").exists)
        XCTAssertFalse(app.elementAcces("bail.terminer.5").exists)
        XCTAssertFalse(app.libelleAcces("Arrivant DU LOT 450").exists, "sans bailleur : absent au plancher")
    }
}

/// La recherche des tests d'interface de #13 (Accès, Prestataires) : par identifiant
/// ou par libellé, quel que soit le type de l'élément.
extension XCUIApplication {
    func elementAcces(_ identifiant: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifiant).firstMatch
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
    /// la crée qu'au défilement.
    @MainActor
    func ouvrirDansPlus(_ libelle: String, jusqua effet: XCUIElement) {
        let plus = descendants(matching: .any)["Plus"].firstMatch
        XCTAssertTrue(plus.apparait())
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
    /// (#336) : « Plus » sur iPhone ; sur iPad en plein écran, la barre latérale, où « Plus »
    /// n'existe pas (#221). Jusqu'à son titre : un toucher perdu se reprend (#183).
    @MainActor
    func ouvrirLeProfil() {
        let titre = navigationBars["Profil"]
        guard UIDevice.current.userInterfaceIdiom == .pad else {
            return ouvrirDansPlus("Profil", jusqua: titre)
        }
        let entree = descendants(matching: .any).matching(identifier: "barre.profil").firstMatch
        XCTAssertTrue(entree.apparait(), "« Profil » dans la barre latérale")
        toucher(entree, jusqua: titre)
    }

    @MainActor
    func capturerAcces(_ nom: String, dans test: XCTestCase) {
        let piece = XCTAttachment(screenshot: screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        test.add(piece)
    }
}
