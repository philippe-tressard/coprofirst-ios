// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le principal du paquet (`EmpreinteDesTests`) arrête chaque test à son premier échec (#523) :
/// lu ici dans le CORPS d'un test d'une classe qui ne le pose pas — un drapeau posé trop tard,
/// ou par un observateur que XCTest n'appelle pas, rougirait ce test. Compilé dans les trois
/// paquets d'interface (project.yml) : l'iPhone, l'Apple TV et la montre. Sans lancer l'app.
final class ArretAuPremierEchecUITests: XCTestCase {
    func testLePrincipalArreteChaqueTestASonPremierEchec() {
        XCTAssertFalse(continueAfterFailure, "posé par EmpreinteDesTests.testCaseWillStart (#523)")
    }
}
