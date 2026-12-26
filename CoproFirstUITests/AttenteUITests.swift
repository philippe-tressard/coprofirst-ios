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
