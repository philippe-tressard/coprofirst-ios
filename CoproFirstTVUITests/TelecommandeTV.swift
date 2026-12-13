// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Les gestes communs des tests de la TV (#582) : lancer sur le serveur simulé, trouver par
/// identifiant, attendre le focus, aller à un menu de la barre — écrits une fois.
extension XCUIApplication {
    /// La TV du compte de démo, sur le serveur simulé.
    @MainActor
    static func tvSimulee(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-hall", "fil"] + arguments
        app.launch()
        return app
    }

    @MainActor
    func parIdentifiant(_ identifiant: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifiant).firstMatch
    }

    /// L'élément qui a le focus et dont l'identifiant commence ainsi (une carte, une alerte…).
    @MainActor
    func focaliseSous(_ debut: String) -> XCUIElement {
        descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND hasFocus == true", debut)
        ).firstMatch
    }

    /// L'élément a-t-il le focus ? Attendu, jamais lu d'un coup.
    @MainActor
    func focalise(_ identifiant: String) -> Bool {
        parIdentifiant(identifiant).attendre("hasFocus == true")
    }

    /// Les menus de la barre, dans leur ordre.
    static let menus = ["Accueil", "Alertes", "Fil", "Communauté", "Réglages"]

    /// Monte à la barre des menus, glisse jusqu'au menu `libelle`, le choisit, et attend sa page.
    /// Sans supposer d'où part le focus : un glissé à la fois, jusqu'à l'état voulu.
    @MainActor
    func allerAuMenu(_ libelle: String, page: String) -> Bool {
        let menu = descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND hasFocus == true", libelle)
        ).firstMatch
        let barre = descendants(matching: .any).matching(
            NSPredicate(format: "label IN %@ AND hasFocus == true", Self.menus)
        ).firstMatch
        var glisses = 0
        while glisses < 4, !barre.sonde() {
            XCUIRemote.shared.press(.up)
            glisses += 1
        }
        glisses = 0
        while glisses < 5, !menu.sonde() {
            XCUIRemote.shared.press(.right)
            glisses += 1
        }
        XCUIRemote.shared.press(.select)
        return parIdentifiant(page).apparait()
    }
}
