// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La FRAPPE des tests d'interface (#788) : le seul fichier où `typeText` s'écrit
/// (`scripts/verifier-touchers.sh`). Le 24/12/2026 (run 51603548643), la recherche des comptes a été
/// touchée par un `tap()` nu au sortir d'un gel de 43 s : le champ n'a jamais pris le focus, et la
/// frappe a arrêté le test (« Neither element nor any descendant has keyboard focus ») sans rien rejouer.
extension XCUIApplication {
    /// SAISIR dans un champ : le toucher commun, rejoué et déclaré tant que le champ n'a pas le focus
    /// du clavier (`toucher`), puis la frappe. La frappe ne se rejoue JAMAIS : elle doublerait le texte.
    /// Un champ qui a déjà le focus n'est pas retouché : le doigt y déplacerait le curseur.
    @MainActor
    func saisir(
        _ texte: String, dans champ: XCUIElement, essais: Int = 10, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(champ.apparait(), "à saisir : \(champ) absent", file: file, line: line)
        if !Self.aLeFocus(champ) { toucher(champ, essais: essais, file: file, line: line) }
        saisirAuFocus(texte, dans: champ, file: file, line: line)
    }

    /// SAISIR là où l'app a donné ELLE-MÊME le focus — le mot de passe d'une connexion préremplie, une
    /// feuille de réponse, le champ d'une alerte (sans `champ` : celui qui a le focus). Rien n'est
    /// touché : un focus que l'app ne donne pas est un défaut de l'app, qu'un toucher cacherait.
    @MainActor
    func saisirAuFocus(
        _ texte: String, dans champ: XCUIElement? = nil, file: StaticString = #filePath, line: UInt = #line
    ) {
        let cible = champ ?? descendants(matching: .any).matching(NSPredicate(format: Attente.focus)).firstMatch
        XCTAssertTrue(cible.apparait(), "à saisir : \(cible) absent", file: file, line: line)
        XCTAssertTrue(
            Self.aLeFocus(cible) || cible.attendre(Attente.focus), "à saisir : \(cible) n'a pas le focus du clavier",
            file: file, line: line)
        cible.typeText(texte)
    }

    /// Le geste qui ferme un champ de RECHERCHE : la touche « Rechercher » du clavier, la saisie reste
    /// (#895) : le retour est cette touche. Ni le glissé ni un toucher ailleurs ne le ferment : au
    /// pliable ouvert, il couvre les intercalaires.
    @MainActor
    func fermerParRechercher(_ champ: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        saisirAuFocus("\n", dans: champ, file: file, line: line)
        XCTAssertTrue(keyboards.firstMatch.disparait(), "la touche Rechercher ferme le clavier", file: file, line: line)
    }

    @MainActor
    private static func aLeFocus(_ champ: XCUIElement) -> Bool {
        NSPredicate(format: Attente.focus).evaluate(with: champ)
    }
}
