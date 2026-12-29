// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « À confirmer » (#881), contre l'API simulée : une Suite y mène, la clôture qui en sort montre sa date.
final class AConfirmerUITests: XCTestCase {
    @MainActor
    private func ouvrirLaSuite(_ app: XCUIApplication) {
        app.toucher(app.elementAcces("affaire.suite"), jusqua: app.elementAcces("suite.etat"))
    }

    @MainActor
    private func ouvrirLeDossier(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        ouvrirLaSuite(app)
        return app
    }

    /// Un état du menu ouvert, par son libellé et jamais par son type, qui change avec iOS.
    @MainActor
    private func etat(_ libelle: String, dans app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[libelle].firstMatch
    }

    /// Au très grand texte, le menu du système DÉFILE : l'état existe sous son bord, et le toucher y tombait à
    /// côté, ce qui refermait le menu sans rien choisir. On l'y amène comme au doigt, tenu à la fin : aucun élan.
    @MainActor
    private func derouler(jusqua choix: XCUIElement, dans app: XCUIApplication) {
        let origine = app.coordinate(withNormalizedOffset: .zero)
        Attente.repeter(auPlus: 6, tantQue: !Attente.entier(choix.frame, dans: vueDuMenu(app), fenetre: app.frame)) {
            let vue = vueDuMenu(app), pas = vue.height * 0.2 * (choix.frame.midY > vue.midY ? 1 : -1)
            origine.withOffset(CGVector(dx: vue.midX, dy: vue.midY + pas)).press(
                forDuration: 0.05, thenDragTo: origine.withOffset(CGVector(dx: vue.midX, dy: vue.midY - pas)),
                withVelocity: 300, thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(Attente.entier(choix.frame, dans: vueDuMenu(app), fenetre: app.frame), "\(choix) hors du menu")
        LancementCaptures.capturer("aconfirmer-0-le-menu-\(choix.label)")
    }

    /// Ce que le menu MONTRE : sa liste s'annonce plus haute que le cadre qui la coupe (1316 pour 1010 points,
    /// Duo fermé), un voisin de même coin et de même largeur. Le menu est la dernière liste de l'écran.
    @MainActor
    private func vueDuMenu(_ app: XCUIApplication) -> CGRect {
        var pile: [any XCUIElementSnapshot] = (try? app.snapshot()).map { [$0] } ?? []
        var listes: [CGRect] = [], cadres: [CGRect] = []
        while let element = pile.popLast() {
            if element.elementType == .collectionView { listes.append(element.frame) }
            cadres.append(element.frame)
            pile.append(contentsOf: element.children.reversed())
        }
        guard let liste = listes.last else { return .zero }
        return cadres.filter {
            abs($0.minX - liste.minX) < 1 && abs($0.minY - liste.minY) < 1 && abs($0.width - liste.width) < 1
                && $0.height > liste.height / 3
        }.min { $0.height < $1.height } ?? liste
    }

    @MainActor
    private func choisir(_ libelle: String, dans app: XCUIApplication) {
        let menu = app.elementAcces("suite.etat")
        app.toucher(menu, jusqua: etat(libelle, dans: app))
        derouler(jusqua: etat(libelle, dans: app), dans: app)
        app.choisir(
            etat(libelle, dans: app), dans: menu, jusqua: app.elementDisant("suite.etat", libelle))
    }

    @MainActor
    func testUnDossierAConfirmerSeClotAvecSaDate() throws {
        let app = ouvrirLeDossier(["-contrat", "4.41.0"])
        choisir("À confirmer", dans: app)
        XCTAssertFalse(app.elementAcces("suite.fin").sonde(), "rien à dater : il ne se clôt pas")
        LancementCaptures.capturer("aconfirmer-1-la-suite")
        app.toucher(app.elementAcces("suite.enregistrer"))
        XCTAssertTrue(app.elementAcces("suite.etat").disparait())
        LancementCaptures.capturer("aconfirmer-2-la-fiche")

        ouvrirLaSuite(app)
        XCTAssertFalse(app.elementAcces("suite.fin").sonde(), "l'état gardé ne se date pas")
        choisir("Résolu", dans: app)
        XCTAssertTrue(app.amener(app.elementAcces("suite.fin"), pourLire: true), "la date de fin")
        LancementCaptures.capturer("aconfirmer-3-la-date")
        app.toucher(app.elementAcces("suite.enregistrer"))
        XCTAssertTrue(app.elementAcces("suite.etat").disparait(), "la clôture est partie")
    }

    @MainActor
    func testUneInstallationAnterieureNeLeProposePas() throws {
        let app = ouvrirLeDossier([])
        app.toucher(app.elementAcces("suite.etat"), jusqua: etat("Résolu", dans: app))
        XCTAssertFalse(etat("À confirmer", dans: app).sonde())
    }
}
