// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// #878 : toucher un compte dont seul le haut de la ligne dépasse de la barre du bas figeait l'app
/// (la pile paresseuse réestimait sans fin ses hauteurs pendant la montée de la feuille). La ligne
/// se PLACE avant d'être touchée : sans cela, l'essai ne passe par cette position que par hasard.
/// Vu en CI seulement (iOS 26.5) : au poste, ces essais passaient avec ou sans le défaut.
final class LigneAuBordUITests: XCTestCase {
    @MainActor
    func testLaFicheSOuvreLigneA8PourCent() throws { ouvrirAuBord(part: 0.08) }

    @MainActor
    func testLaFicheSOuvreLigneA6PourCent() throws { ouvrirAuBord(part: 0.06) }

    @MainActor
    func testLaFicheSOuvreLigneA4PourCent() throws { ouvrirAuBord(part: 0.04) }

    /// `part` : où tombe le toucher, en part de la hauteur de la ligne — le milieu de ce qui dépasse.
    @MainActor
    private func ouvrirAuBord(part: CGFloat) {
        let app = LancementCaptures.lancer(
            taille: .ax5, arguments: ["-compte", "administrateur", "-contrat", "4.32.0"])
        app.ouvrirDansPlus("Admin", jusqua: app.elementAcces("onglet.maintenance"))
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateurs.recherche"))
        let compte = app.elementAcces("admin.utilisateur.15")
        XCTAssertTrue(app.amener(compte, essais: 20), "le compte est dans la liste")
        let barre = app.tabBars.firstMatch.frame.minY
        var ecart = CGFloat.infinity
        Attente.repeter(auPlus: 6, tantQue: abs(ecart) > 6) {
            let cadre = compte.frame
            ecart = barre - part * 2 * cadre.height - cadre.minY
            guard abs(ecart) > 6 else { return }
            let depart = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            // Lent et tenu : aucun élan ; les 10 points de plus sont ceux que le défilement absorbe.
            depart.press(
                forDuration: 0.1, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: ecart + (ecart > 0 ? 10 : -10))),
                withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertLessThanOrEqual(abs(ecart), 6, "la ligne n'est pas placée : \(compte.frame), barre à \(barre)")
        app.toucher(compte, jusqua: app.elementAcces("admin.fiche.fermer"))
    }
}
