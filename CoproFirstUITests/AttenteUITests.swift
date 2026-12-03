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
