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
        // Déjà là : le menu ne le proposerait pas, et resterait ouvert.
        if effet.exists { return }
        var perte = perte, provoquee = false
        for reprise in 0...Attente.reprises {
            if reprise > 0, !reprendre(choix, jusqua: effet, reprise: reprise, provoquee: provoquee) { return }
            if !choix.exists, !presenterLeMenu(menu, offrant: choix, file: file, line: line) { break }
            provoquee = provoquee || perte != nil
            toucherOuPerdre(choix, perte, file: file, line: line)
            perte = nil
        }
        XCTAssertTrue(
            effet.apparait(), "choix de \(choix) sans effet (\(effet)) — arbre à l'échec :\n\(debugDescription)",
            file: file, line: line)
    }

    /// Avant une reprise : `false` si l'effet est venu entre-temps ; sinon, la reprise s'écrit au journal.
    @MainActor
    private func reprendre(_ choix: XCUIElement, jusqua effet: XCUIElement, reprise: Int, provoquee: Bool) -> Bool {
        if effet.attendre("exists == true", pendant: Attente.effet) { return false }
        // Refermé, le menu a peut-être porté un choix dont l'effet tarde : rouvert, il ne le proposerait
        // plus et resterait ouvert sous le geste suivant. L'effet a donc d'abord son plafond.
        if !choix.exists, !provoquee, effet.apparait() { return false }
        let constat = "\(effet), \(choix.exists ? "choix encore offert" : "menu refermé")"
        if provoquee, reprise == 1 {
            // La reprise que le test PROVOQUE n'est pas un toucher perdu sous charge : elle ne
            // s'annonce pas comme lui au résumé de la CI (le motif « ↻ reprise du »).
            print("↺ reprise provoquée (#685) : \(choix) sans effet (\(constat))")
        } else {
            tracerReprise("toucher", reprise, choix, constat)
        }
        return true
    }

    /// Le menu ouvert, jusqu'à ce qu'il offre `choix`. Un choix qui a porté allonge la liste : le menu
    /// peut passer sous le bord de la feuille, à mi-hauteur sur l'iPad, « touchable » pour XCUITest et
    /// touché hors d'elle (#685). Il s'amène donc ENTIER dans la PLUS PETITE liste qui le porte (une
    /// liste englobante, la page sous la feuille, le dirait entier).
    ///
    /// Le menu peut aussi avoir QUITTÉ l'arbre (#713) : poussé sous l'écran par la ligne ajoutée, il
    /// n'existe plus, la liste ne créant pas ce qu'elle n'affiche pas. Toute lecture de ses propriétés
    /// (`identifier`, `frame`) levait alors « Failed to get matching snapshot », une erreur que rien ne
    /// rattrape (main 42da201 et 60e847c). Il revient donc dans l'arbre AVANT d'être lu.
    @MainActor
    private func presenterLeMenu(
        _ menu: XCUIElement, offrant choix: XCUIElement, file: StaticString, line: UInt
    ) -> Bool {
        guard amener(menu, essais: 6, jusqua: { true }) else {
            XCTFail("le menu \(menu) introuvable, même en faisant défiler la feuille (#713)", file: file, line: line)
            return false
        }
        let liste = collectionViews.containing(.any, identifier: menu.identifier).allElementsBoundByIndex
            .min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        amener(menu, essais: 6) {
            guard let liste, liste.exists else { return true }
            return Attente.entier(menu.frame, dans: liste.frame, fenetre: frame)
        }
        toucher(menu, file: file, line: line)
        return choix.apparait()
    }

    /// Le choix touché ; ou, dans le test qui la provoque, sa `perte`.
    @MainActor
    private func toucherOuPerdre(_ choix: XCUIElement, _ perte: PerteDuChoix?, file: StaticString, line: UInt) {
        switch perte {
        case .sansEffet:
            break
        case let .menuReferme(hors):
            toucher(hors, file: file, line: line)
            XCTAssertTrue(choix.disparait(), "le menu refermé sans choix", file: file, line: line)
        case nil:
            toucher(choix, file: file, line: line)
        }
    }
}
