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
}
