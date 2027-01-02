// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Les jugements purs des aides de toucher (`Attente`), sans lancer l'app.
final class AttenteUITests: XCTestCase {
    /// Un onglet à demi hors de sa rangée n'est pas « entier » (#515). La géométrie est celle du
    /// rouge de la PR #513 (job 143721172695) : `onglet.annonces-hall` de x 368,3 à 497,3, la
    /// rangée des onglets de x 20 à 382, la fenêtre de 0 à 402. Jugé sur la fenêtre seule, il
    /// passait pour visible, et le centre de cette partie (x 385) tombait hors de la rangée.
    func testUnOngletADemiHorsDeSaRangeeNEstPasEntier() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let rangee = CGRect(x: 20, y: 168, width: 362, height: 52)
        let aDemi = CGRect(x: 368.3, y: 172, width: 129, height: 44)
        XCTAssertFalse(Attente.entier(aDemi, dans: rangee, fenetre: fenetre), "à demi hors de sa rangée")
        let auBord = CGRect(x: 260, y: 172, width: 129, height: 44)
        XCTAssertTrue(fenetre.contains(auBord), "dans la fenêtre…")
        XCTAssertFalse(Attente.entier(auBord, dans: rangee, fenetre: fenetre), "…mais pas dans sa rangée")
        let dedans = CGRect(x: 240, y: 172, width: 129, height: 44)
        XCTAssertTrue(Attente.entier(dedans, dans: rangee, fenetre: fenetre), "entier dans sa rangée")
    }

    /// Une rangée plus large que la fenêtre ne compte que pour sa partie à l'écran.
    func testLaRangeeSeLitDansLaFenetre() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let large = CGRect(x: -100, y: 168, width: 700, height: 52)
        XCTAssertFalse(Attente.entier(CGRect(x: 380, y: 172, width: 60, height: 44), dans: large, fenetre: fenetre))
        XCTAssertTrue(Attente.entier(CGRect(x: 300, y: 172, width: 60, height: 44), dans: large, fenetre: fenetre))
        XCTAssertFalse(Attente.entier(.zero, dans: large, fenetre: fenetre), "un cadre vide n'est jamais entier")
    }

    /// Un onglet LARGE qui dépasse un peu à droite se ramène par un glissé COURT vers la gauche
    /// (PR #517, job 143837773191) : `onglet.badges` de x 179,3 à 390,7, la rangée de 20 à 382.
    /// Le sens se lisait sur `minX > milieu` : six glissés vers la droite l'éloignaient. Puis un
    /// glissé d'une demi-fenêtre le jetait de l'autre côté (x -8 au poste) : il manquait 9 pt.
    func testUnOngletQuiDepasseUnPeuSeRameneParUnGlisseCourt() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let rangee = CGRect(x: 20, y: 168, width: 362, height: 52)
        let large = CGRect(x: 179.3, y: 172, width: 211.4, height: 44)
        XCTAssertEqual(Attente.glisse(large, dans: rangee, fenetre: fenetre), -32.7, accuracy: 0.01, "9 pt + la marge")
        let rejete = CGRect(x: -8, y: 172, width: 211.4, height: 44)
        XCTAssertEqual(Attente.glisse(rejete, dans: rangee, fenetre: fenetre), 52, accuracy: 0.01, "vers la droite")
        let dedans = CGRect(x: 100, y: 172, width: 211.4, height: 44)
        XCTAssertEqual(Attente.glisse(dedans, dans: rangee, fenetre: fenetre), 0, "entier : rien à glisser")
    }

    /// Une rangée plus longue que six glissés (#765) : l'onglet Fiches, encore à 1 382 points après eux.
    func testUneRangeeLongueSeParcourtEnEntier() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let rangee = CGRect(x: 20, y: 116, width: 362, height: 66)
        let loin = CGRect(x: 2588, y: 120, width: 169, height: 58)
        XCTAssertEqual(Attente.glisses(loin, dans: rangee, fenetre: fenetre, essais: 6), 14)
        let proche = CGRect(x: 380, y: 120, width: 169, height: 58)
        XCTAssertEqual(Attente.glisses(proche, dans: rangee, fenetre: fenetre, essais: 6), 6)
        XCTAssertEqual(Attente.glisses(nil, dans: rangee, fenetre: fenetre, essais: 6), 6, "pas encore créé")
    }

    /// L'iPhone pliable ouvert (#913) : la rangée tient dans la page de gauche, le glissé n'en sort pas.
    func testUneRangeeEtroiteNeSeGlissePasAuDela() {
        let fenetre = CGRect(x: 0, y: 0, width: 951, height: 669)
        let rangee = CGRect(x: 0, y: 188, width: 360, height: 52)
        let loin = CGRect(x: 1_200, y: 192, width: 181, height: 44)
        XCTAssertEqual(Attente.glisse(loin, dans: rangee, fenetre: fenetre), -216, accuracy: 0.01)
        XCTAssertEqual(Attente.glisses(loin, dans: rangee, fenetre: fenetre, essais: 2), 7)
        let iPhone = CGRect(x: 0, y: 0, width: 402, height: 874)
        XCTAssertEqual(Attente.pleinGlisse(dans: iPhone, fenetre: iPhone), 201, "une demi-fenêtre, inchangé")
    }

    /// Une page plus longue que dix glissés (#767), et un élément resté au-dessus : la géométrie des deux rouges.
    func testUnePageLongueSeParcourtDuBonCote() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let loin = Attente.defilement(
            CGRect(x: 36, y: 4909.7, width: 330, height: 182.7), fenetre: fenetre, essais: 10)
        XCTAssertFalse(loin.remonte)
        XCTAssertEqual(loin.glisses, 22)
        let dessus = Attente.defilement(
            CGRect(x: 36, y: -605.7, width: 253, height: 116.7), fenetre: fenetre, essais: 10)
        XCTAssertTrue(dessus.remonte)
        XCTAssertEqual(dessus.glisses, 10)
        XCTAssertFalse(Attente.defilement(nil, fenetre: fenetre, essais: 10).remonte, "pas encore créé : on descend")
    }

    /// Sur une fenêtre large, le doigt se pose DANS la colonne de gauche (#819) : le document du Fil de
    /// l'iPad, resté sous l'écran. Sur l'iPhone, ou à cheval sur le milieu, il reste au milieu.
    func testLeGlissePartDansLaColonneDeGauche() {
        let large = CGRect(x: 0, y: 0, width: 1376, height: 1032)
        let document = CGRect(x: 340, y: 1015, width: 320, height: 131)
        XCTAssertEqual(
            Attente.defilement(document, fenetre: large, essais: 10).colonne, 500.0 / 1376, accuracy: 0.001)
        let aCheval = CGRect(x: 340, y: 1015, width: 700, height: 44)
        XCTAssertEqual(Attente.defilement(aCheval, fenetre: large, essais: 10).colonne, 0.5)
        let etroite = CGRect(x: 0, y: 0, width: 402, height: 874)
        let vignette = CGRect(x: 16, y: 900, width: 100, height: 44)
        XCTAssertEqual(Attente.defilement(vignette, fenetre: etroite, essais: 10).colonne, 0.5)
    }

    /// Une feuille de l'iPad est centrée (#807) : le glissé qui ramène un élément sous sa barre part SOUS
    /// elle, jamais au-dessus de la feuille ni sur la barre. La géométrie du rouge (iPad Pro 13 pouces) :
    /// la feuille de y 358 à 1 008, sa barre de 368 à 422. L'iPhone garde ses glissés d'avant.
    func testLeGlisseSousUneBarrePartDansLaFeuille() {
        let ipad = CGRect(x: 0, y: 0, width: 1032, height: 1376)
        let feuille = CGRect(x: 226, y: 358, width: 580, height: 650)
        let barre = CGRect(x: 226, y: 368, width: 580, height: 54)
        for present in [true, false] {
            let (depart, arrivee) = Attente.glisseSous(barre, sens: 1, present: present, fenetre: ipad)
            XCTAssertGreaterThan(depart * ipad.height, barre.maxY, "sous la barre")
            XCTAssertGreaterThan(arrivee, depart, "le contenu descend")
            XCTAssertLessThan(arrivee * ipad.height, feuille.maxY, "dans la feuille")
        }
        let monte = Attente.glisseSous(barre, sens: -1, present: true, fenetre: ipad)
        XCTAssertGreaterThan(monte.depart * ipad.height, barre.maxY, "il part de la feuille en montant aussi")
        XCTAssertLessThan(monte.arrivee, monte.depart, "le contenu monte")

        let iphone = CGRect(x: 0, y: 0, width: 402, height: 874)
        let enHaut = CGRect(x: 0, y: 78, width: 402, height: 54)
        let la = Attente.glisseSous(enHaut, sens: 1, present: true, fenetre: iphone)
        XCTAssertTrue(la == (0.3, 0.45), "l'iPhone : inchangé")
        let absent = Attente.glisseSous(enHaut, sens: 1, present: false, fenetre: iphone)
        XCTAssertTrue(absent == (0.25, 0.6), "l'iPhone, élément absent : inchangé")
    }

    /// Un champ passé sous la barre d'une feuille de l'iPad se ramène en DESCENDANT, d'un doigt posé dans la
    /// feuille (#499, main ae1f3031, « Échantillon (iPad 2/2) ») : la géométrie mesurée de « Modifier ».
    func testUnChampPasseSousLaBarreDUneFeuilleRedescend() {
        let ipad = CGRect(x: 0, y: 0, width: 1032, height: 1376)
        let feuille = CGRect(x: 226, y: 358, width: 580, height: 650)
        let barre = CGRect(x: 226, y: 368, width: 580, height: 54)
        let titre = CGRect(x: 266, y: 390, width: 500, height: 22)
        XCTAssertTrue(Attente.defilement(titre, fenetre: ipad, haut: barre.maxY, essais: 10).remonte)
        XCTAssertFalse(Attente.defilement(titre, fenetre: ipad, essais: 10).remonte, "aucune barre ne le cache")

        let retour = Attente.retour(sous: barre, fenetre: ipad, glisses: 10)
        XCTAssertGreaterThan(retour.depart * ipad.height, barre.maxY, "sous la barre, pas au-dessus de la feuille")
        XCTAssertLessThan(retour.arrivee * ipad.height, feuille.maxY, "dans la feuille")
        XCTAssertGreaterThanOrEqual(
            CGFloat(retour.fois) * (retour.arrivee - retour.depart), 10 * 0.25, "il revient d'aussi loin")

        let enPage = Attente.Glisse(depart: 0.25, arrivee: 0.5, fois: 10)
        let enHaut = CGRect(x: 0, y: 32, width: 1032, height: 54)
        XCTAssertEqual(Attente.retour(sous: enHaut, fenetre: ipad, glisses: 10), enPage, "une page")
        XCTAssertEqual(Attente.retour(sous: nil, fenetre: ipad, glisses: 10), enPage, "aucune barre")
        let iphone = CGRect(x: 0, y: 0, width: 402, height: 874)
        let interdit: () -> CGRect? = { XCTFail("requête inutile"); return nil }
        XCTAssertEqual(Attente.retour(sous: interdit(), fenetre: iphone, glisses: 10), enPage, "inchangé")
    }

    /// Un bouton passé ENTIER derrière la barre d'onglets flottante n'en est pas un onglet (#590).
    /// La géométrie est celle du rouge de main 21651bf (run 48924691630) : `avis.9.retirer` de
    /// y 813,3 à 847, la barre de 791 à 874. Contenu dans son cadre, il passait pour l'un de ses
    /// boutons : rien n'était retranché, et le toucher ouvrait l'onglet Résidence.
    func testUnBoutonCacheDerriereLaBarreDOngletsNEnEstPasUnOnglet() {
        let barre = CGRect(x: 0, y: 791, width: 402, height: 83)
        let retirer = CGRect(x: 64, y: 813.3, width: 155.7, height: 33.7)
        XCTAssertTrue(barre.contains(retirer), "dans le cadre de la barre…")
        XCTAssertFalse(Attente.porte(retirer, barre: barre) { false }, "…mais pas l'un de ses boutons")
        let onglet = CGRect(x: 106.2, y: 795, width: 83.3, height: 54)
        XCTAssertTrue(Attente.porte(onglet, barre: barre) { true }, "un onglet de la barre")
        let auDessus = CGRect(x: 64, y: 762, width: 166.3, height: 32)
        XCTAssertFalse(Attente.porte(auDessus, barre: barre) { true }, "à demi dessus : jamais porté")
    }

    /// Une pastille passée sous la barre de navigation (DelegationsCSUITests, #499) : ses cadres à
    /// l'échec. Elle est cachée ; un bouton de la barre, ce qui est dessous, une barre couverte : non.
    func testLaBarreDuHautCacheCeQuiPasseDessous() {
        let barre = CGRect(x: 0, y: 62, width: 402, height: 54)
        let pastille = CGRect(x: 197, y: 90.7, width: 105.3, height: 44)
        XCTAssertTrue(Attente.masqueEnHaut(pastille, barre: barre, auPremierPlan: { true }, membre: { false }),
                      "son centre est sur la barre")
        XCTAssertFalse(Attente.masqueEnHaut(pastille, barre: barre, auPremierPlan: { false }, membre: { false }),
                       "une feuille couvre la barre : elle ne cache rien")
        let retour = CGRect(x: 16, y: 62, width: 44, height: 44)
        XCTAssertFalse(Attente.masqueEnHaut(retour, barre: barre, auPremierPlan: { true }, membre: { true }),
                       "un de ses boutons")
        let interdit: () -> Bool = { XCTFail("requête inutile"); return false }
        let dessous = CGRect(x: 197, y: 130, width: 105.3, height: 44)
        XCTAssertFalse(Attente.masqueEnHaut(dessous, barre: barre, auPremierPlan: interdit, membre: interdit),
                       "sous la barre : aucune requête")
        let autreColonne = CGRect(x: 500, y: 70, width: 100, height: 44)
        XCTAssertFalse(Attente.masqueEnHaut(autreColonne, barre: barre, auPremierPlan: interdit, membre: interdit),
                       "à côté de la barre : aucune requête")
    }

    /// Le même cas, à l'écran : une ligne du Profil glissée sous la barre, son centre dessus. Le toucher
    /// commun la tenait pour visible, touchait la barre, et la feuille ne s'ouvrait pas (#499).
    @MainActor
    func testUneLignePasseeSousLaBarreSeToucheQuandMeme() {
        let app = LancementCaptures.lancer()
        app.ouvrirLeProfil()
        let barre = app.navigationBars["Profil"]
        let ligne = app.libelleAcces("Modifier le mot de passe")
        XCTAssertTrue(app.amener(ligne))
        let fenetre = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        // Par glissés courts, partis du milieu de l'écran au plus bas : un seul, de 699 pt, sortait la ligne de
        // l'écran, et la liste ne la gardait pas (« No matches found », run 52429433811).
        Attente.repeter(auPlus: 10, tantQue: ligne.frame.midY >= barre.frame.maxY) {
            let hauteur = ligne.frame.midY
            let depart = fenetre.withOffset(CGVector(dx: app.frame.midX, dy: min(hauteur, app.frame.midY)))
            let delta = min(hauteur - barre.frame.maxY + 14, app.frame.height / 4)
            depart.press(
                forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -delta)),
                withVelocity: 200, thenHoldForDuration: 0.2)
        }
        app.immobile(ligne)
        XCTAssertLessThan(ligne.frame.midY, barre.frame.maxY, "la ligne est passée sous la barre")
        app.toucher(ligne)
        XCTAssertTrue(app.elementAcces("motDePasse.actuel").apparait(), "la feuille du mot de passe")
    }

    /// Les deux cadres lus pour `fil.lot` sous iOS 26.5, conteneur puis bouton : le même, à l'arrondi près.
    func testUnMemeCadreALArrondiPres() {
        let conteneur = CGRect(x: 20.000000000000007, y: 70.66666666666666, width: 100, height: 26.66666666666667)
        let bouton = CGRect(x: 20.000000000000007, y: 70.66666666666667, width: 100, height: 26.666666666666657)
        XCTAssertNotEqual(conteneur, bouton, "le cas mesuré")
        XCTAssertTrue(Attente.memeCadre(conteneur, bouton))
        XCTAssertFalse(Attente.memeCadre(conteneur, bouton.offsetBy(dx: 0, dy: 1)), "un autre, plus bas")
        XCTAssertFalse(Attente.memeCadre(conteneur, bouton.insetBy(dx: 1, dy: 0)), "un autre, plus étroit")
    }

    /// Un bouton DE la barre du haut n'est pas caché par elle : le logement du Fil (#499, run 51944636364),
    /// jugé « hors de l'écran », faisait défiler la page pour rien, et le test finissait par tomber.
    @MainActor
    func testUnBoutonDeLaBarreDuHautSeToucheSansDefiler() {
        let app = LancementCaptures.lancer(ecran: "fil", arguments: ["-logement-long"])
        let logement = app.buttons["fil.lot"]
        XCTAssertTrue(logement.apparait())
        app.immobile(logement)
        XCTAssertEqual(app.sousLaBarreDuHaut(app.frame, de: logement, cadre: logement.frame), app.frame)
    }

    /// Une barre d'onglets COUVERTE par une feuille ne cache rien (#590, run 50114143232) : la
    /// cloche se présente par-dessus, la barre reste dans l'arbre, et le bouton de la feuille posé
    /// sur son cadre (`notifications.supprimerSelection`, y 796, h 34 ; la barre de 791 à 874)
    /// était dit « hors de l'écran ». Au premier plan, le bouton de #590 reste caché ; au-dessus
    /// de la barre, rien n'est demandé.
    func testUneBarreDOngletsCouverteParUneFeuilleNeCacheRien() {
        let barre = CGRect(x: 0, y: 791, width: 402, height: 83)
        let supprimer = CGRect(x: 232, y: 796, width: 150, height: 34)
        XCTAssertFalse(Attente.masque(supprimer, barre: barre, auPremierPlan: { false }, membre: { false }),
                       "la feuille couvre la barre : son bouton se touche")
        let retirer = CGRect(x: 64, y: 813.3, width: 155.7, height: 33.7)
        XCTAssertTrue(Attente.masque(retirer, barre: barre, auPremierPlan: { true }, membre: { false }),
                      "barre au premier plan : le bouton est derrière elle")
        let onglet = CGRect(x: 106.2, y: 795, width: 83.3, height: 54)
        XCTAssertFalse(Attente.masque(onglet, barre: barre, auPremierPlan: { true }, membre: { true }),
                       "un de ses onglets")
        let auDessus = CGRect(x: 64, y: 700, width: 166.3, height: 32)
        let interdit: () -> Bool = { XCTFail("requête inutile"); return false }
        XCTAssertFalse(Attente.masque(auDessus, barre: barre, auPremierPlan: interdit, membre: interdit),
                       "au-dessus de la barre : aucune requête")
    }

    /// Une barre DEBOUT, le long du bord (les onglets de l'iPhone Duo fermé, #875), laisse libre ce qui est à
    /// côté d'elle, jusqu'en bas ; celle du bas, seule ou en rangée, retire toujours sa hauteur (#211).
    func testUneBarreDeboutLaisseLibreCeQuiEstACote() {
        let duo = CGRect(x: 0, y: 0, width: 466, height: 678)
        let profil = CGRect(x: 20, y: 394, width: 362, height: 52)
        let cloche = CGRect(x: 394, y: 175, width: 48, height: 48)
        let debout = [408, 458, 508, 558, 608].map { CGRect(x: 396, y: $0, width: 44, height: 44) }
        let libre = Attente.zone(duo, sansBarre: [cloche] + debout)
        XCTAssertEqual(libre, CGRect(x: 0, y: 0, width: 396, height: 678))
        XCTAssertTrue(libre.contains(profil), "« Profil », en pleine vue à gauche de la barre")
        XCTAssertEqual(
            Attente.zone(duo, sansBarre: debout.map { $0.offsetBy(dx: -380, dy: 0) }),
            CGRect(x: 60, y: 0, width: 406, height: 678), "la même, au bord gauche")

        let ecran = CGRect(x: 0, y: 0, width: 402, height: 874)
        let rangee = [20, 110, 200].map { CGRect(x: $0, y: 800, width: 44, height: 44) }
        let auDessus = CGRect(x: 0, y: 0, width: 402, height: 800)
        XCTAssertEqual(Attente.zone(ecran, sansBarre: rangee), auDessus, "le bandeau d'une affaire")
        XCTAssertEqual(Attente.zone(ecran, sansBarre: [rangee[0]]), auDessus, "un bouton seul en bas")
        XCTAssertEqual(Attente.zone(ecran, sansBarre: [cloche]), ecran, "rien dans la moitié basse")
        let ipad = CGRect(x: 320, y: 0, width: 712, height: 1376)
        let large = [334, 500, 660, 820, 980].map { CGRect(x: $0, y: 1312, width: 44, height: 44) }
        XCTAssertEqual(
            Attente.zone(ipad, sansBarre: large), CGRect(x: 320, y: 0, width: 712, height: 1312), "le même, sur iPad")
    }

    /// Loin ou absent : le geste d'avant, une demi-fenêtre, dans le sens du bord dépassé.
    func testUnOngletLoinOuAbsentGardeLeGlisseDUneDemiFenetre() {
        let fenetre = CGRect(x: 0, y: 0, width: 402, height: 874)
        let rangee = CGRect(x: 20, y: 168, width: 362, height: 52)
        let loin = CGRect(x: 450, y: 172, width: 129, height: 44)
        XCTAssertEqual(Attente.glisse(loin, dans: rangee, fenetre: fenetre), -201, "loin à droite")
        let loinAGauche = CGRect(x: -400, y: 172, width: 129, height: 44)
        XCTAssertEqual(Attente.glisse(loinAGauche, dans: rangee, fenetre: fenetre), 201, "loin à gauche")
        XCTAssertEqual(Attente.glisse(nil, dans: rangee, fenetre: fenetre), -201, "pas encore là")
    }
}
