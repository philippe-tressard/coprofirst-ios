// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le choix d'un MENU jusqu'à son effet (#685). Sur l'échantillon iPad, le choix « Eaux de la Ville
/// (fictif) » d'« Ajouter un prestataire » est parti sans effet : synthétisé à t = 146,6 s, l'app au
/// repos, puis la liste inchangée 30 s (PR #684, run 50211435741). Touché nu, rien ne le reprenait. Et
/// `toucher(_:jusqua:)` ne suffit pas : un choix perdu peut aussi REFERMER le menu, et seul un menu
/// rouvert le propose de nouveau. Hors de `Gestes.swift`, comme `AttenteClavier.swift`.
extension XCUIApplication {
    /// Comment le PREMIER choix se perd, dans le test qui provoque la reprise (#685) ; `nil` sinon.
    enum PerteDuChoix {
        /// Le choix n'est pas touché : le menu reste ouvert, le choix toujours offert.
        case sansEffet
        /// Le menu se referme sans rien choisir, par un toucher sur `hors` (une zone neutre).
        case menuReferme(hors: XCUIElement)
    }

    /// `choix`, dans `menu`, jusqu'à `effet`. Le menu s'ouvre s'il est fermé, et se rouvre s'il l'est
    /// encore après un choix sans effet. Chaque reprise s'écrit au journal (« ↻ reprise du toucher
    /// n/N : … », que `scripts/bilan_tests_ui.py` déclare), avec ce qu'elle a trouvé — le choix encore
    /// offert, ou le menu refermé : le prochain rouge dira lequel des deux, sans le rejouer.
    ///
    /// Sûr à reprendre parce que l'APP ne propose que ce qui n'est pas encore choisi (`disponibles` de
    /// `SectionPrestataires`) : un choix qui a porté sort du menu, et l'effet se lit avant chaque reprise.
    /// Un menu qui garde ses choix une fois pris n'a pas ce point commun. `choix` ne désigne que l'entrée
    /// du menu, jamais la ligne qu'elle ajoute, qui porte le même libellé.
    @MainActor
    func choisir(
        _ choix: XCUIElement, dans menu: XCUIElement, jusqua effet: XCUIElement, perte: PerteDuChoix? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        var perte = perte, provoquee = false
        for reprise in 0...Attente.reprises {
            if reprise > 0 {
                if effet.attendre("exists == true", pendant: Attente.effet) { return }
                let constat = "\(effet), \(choix.exists ? "choix encore offert" : "menu refermé")"
                if provoquee, reprise == 1 {
                    // La reprise que le test PROVOQUE n'est pas un toucher perdu sous charge : elle ne
                    // s'annonce pas comme lui au résumé de la CI (le motif « ↻ reprise du »).
                    print("↺ reprise provoquée (#685) : \(choix) sans effet (\(constat))")
                } else {
                    tracerReprise("toucher", reprise, choix, constat)
                }
            }
            if !choix.exists {
                // Un choix qui a porté allonge la liste : le menu peut passer sous le bord de la feuille,
                // à mi-hauteur sur l'iPad, « touchable » pour XCUITest et touché hors d'elle (#685) — il
                // s'amène ENTIER dans la liste qui le porte.
                let liste = collectionViews.containing(.any, identifier: menu.identifier).firstMatch
                amener(menu, essais: 6) {
                    !liste.exists || Attente.entier(menu.frame, dans: liste.frame, fenetre: frame)
                }
                toucher(menu, file: file, line: line)
                guard choix.apparait() else { break }
            }
            switch perte {
            case .sansEffet:
                provoquee = true
            case let .menuReferme(hors):
                provoquee = true
                toucher(hors, file: file, line: line)
                XCTAssertTrue(choix.disparait(), "le menu refermé sans choix", file: file, line: line)
            case nil:
                toucher(choix, file: file, line: line)
            }
            perte = nil
        }
        XCTAssertTrue(
            effet.apparait(), "choix de \(choix) sans effet (\(effet)) — arbre à l'échec :\n\(debugDescription)",
            file: file, line: line)
    }
}
