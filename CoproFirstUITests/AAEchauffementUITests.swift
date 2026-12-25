// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// L'ÉCHAUFFEMENT d'un lot de CI (#808), et rien d'autre : il ne juge pas l'app.
///
/// Sur un runner, le simulateur gèle surtout dans les cinq minutes qui suivent le premier test
/// (86 silences sur 113, trois exécutions de `main` du 25/12/2026). Il lance l'app, touche un
/// champ et frappe, jusqu'à `calmesVoulus` tours calmes de suite, ou jusqu'à l'heure de fin
/// (`TEST_RUNNER_ECHAUFFEMENT_FIN`, en secondes d'époque, posée par `scripts/tests-simulateur.sh`).
///
/// Son nom le place en tête : xcodebuild joue les classes par ordre alphabétique, et
/// `scripts/echauffement.py` dit INCONNU s'il joue ailleurs. Son échec est ATTENDU au sens de
/// XCTest : il ne rougit pas le lot, le même script le dit au résumé, et il n'excuse aucun test
/// tombé après lui.
@MainActor
final class AAEchauffementUITests: XCTestCase {
    private static let calmesVoulus = 2

    func testEchauffer() {
        let heure = ProcessInfo.processInfo.environment["ECHAUFFEMENT_FIN"].flatMap(TimeInterval.init)
        let fin = heure.map(Date.init(timeIntervalSince1970:))
        let reste = fin.map { "\($0.timeIntervalSinceNow.rounded()) s avant la fin" }
        print("Échauffement : \(reste ?? "AUCUNE heure de fin reçue, un seul tour")")
        XCTExpectFailure("l'échauffement ne juge rien (#808)", options: .nonStrict()) {
            var calmes = 0
            // Un tour de plus ne commence que s'il tient avant la fin, à sa durée calme la plus longue.
            repeat {
                calmes = unTour() ? calmes + 1 : 0
            } while calmes < Self.calmesVoulus && (fin?.timeIntervalSinceNow ?? 0) >= Attente.tourLent
        }
    }

    /// Un tour, du lancement à la frappe : vrai s'il n'a pas été lent.
    private func unTour() -> Bool {
        let debut = Date()
        let app = LancementCaptures.lancer(ecran: "connexion")
        app.saisir("a", dans: app.textFields["connexion.email"])
        let duree = Date().timeIntervalSince(debut)
        print("Échauffement : un tour en \(duree.rounded()) s")
        return duree < Attente.tourLent
    }
}
