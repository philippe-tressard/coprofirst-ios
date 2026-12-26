// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Une alerte touchée dans la cloche (#809), contre l'API simulée (`BoiteSimulee`) : elle ouvre ce
/// dont elle parle, sinon son texte se déplie. Captures : `LancementCaptures`.
final class ClocheUITests: XCTestCase {
    @MainActor
    private func ouvrirLaCloche() -> XCUIApplication {
        let app = LancementCaptures.lancer()
        app.toucher(app.elementAcces("cloche"), jusqua: app.elementAcces("notifications.modifier"))
        return app
    }

    @MainActor
    func testUneAlerteOuvreSonDossierEtSeMarqueLue() throws {
        let app = ouvrirLaCloche()
        let alerte = app.elementAcces("notification.5")
        XCTAssertTrue(alerte.apparait())
        LancementCaptures.capturer("cloche-1-liste")
        XCTAssertTrue(app.ouvrirAffaire(alerte, numero: "A-0041"), "la feuille se referme, le dossier s'ouvre")
        LancementCaptures.capturer("cloche-2-dossier")
    }

    @MainActor
    func testUneAlerteDeSondageOuvreLaCommunaute() throws {
        let app = ouvrirLaCloche()
        let sondages = app.elementAcces("communaute.onglet.sondages")
        app.toucher(app.elementAcces("notification.3"), jusqua: sondages)
        XCTAssertTrue(sondages.apparait())
        XCTAssertFalse(app.elementAcces("notifications.ok").exists, "la feuille s'est refermée")
    }

    /// Sans écran à ouvrir, la cloche reste, et le texte coupé à trois lignes se lit en entier.
    @MainActor
    func testUneAlerteSansEcranDeplieSonTexte() throws {
        let app = ouvrirLaCloche()
        let alerte = app.elementAcces("notification.4")
        XCTAssertTrue(alerte.apparait())
        let fermee = alerte.frame.height
        // Lue d'un même geste : c'est l'effet qu'on attend, l'alerte n'étant plus « Non lue ».
        let lue = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'notification.4' AND value != 'Non lue'")).firstMatch
        app.toucher(alerte, jusqua: lue)
        app.immobile(alerte)
        XCTAssertGreaterThan(alerte.frame.height, fermee + 10, "le texte entier se lit")
        XCTAssertTrue(app.elementAcces("notifications.ok").exists, "la cloche reste ouverte")
        LancementCaptures.capturer("cloche-3-depliee")
    }
}
