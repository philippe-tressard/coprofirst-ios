// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import XCTest

/// Le principal du paquet de tests (`NSPrincipalClass`, project.yml) : créé au chargement,
/// avant tout test, il imprime l'empreinte des sources COMPILÉE dans ce binaire
/// (`EmpreinteSources`, écrite par `scripts/empreinte_tests.py`). `scripts/tests-simulateur.sh`
/// la compare à celle du source : un binaire périmé — le passage précédent, resté installé
/// sur le simulateur (#328) — ou muet rend le passage INCONNU, jamais vert.
///
/// Il observe aussi chaque test, pour l'arrêter à son PREMIER échec (#523) : posé ici, en un
/// seul lieu, pour toute classe des trois paquets d'interface — `scripts/verifier-arret-echec.py`
/// refuse toute autre écriture du drapeau, `ArretAuPremierEchecUITests` le lit en vigueur.
@objc(EmpreinteDesTests)
final class EmpreinteDesTests: NSObject, XCTestObservation {
    override init() {
        super.init()
        print("Empreinte des tests jouée : \(EmpreinteSources.valeur)")
        XCTestObservationCenter.shared.addTestObserver(self)
    }

    /// Avant le `setUp` du test. Sans lui, un toucher perdu laissait chaque assertion suivante
    /// attendre à son tour : 40 min pour `SondageUITests`, jusqu'à la coupure du job (#523).
    func testCaseWillStart(_ testCase: XCTestCase) {
        testCase.continueAfterFailure = false
    }
}
