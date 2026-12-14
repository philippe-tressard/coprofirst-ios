// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le clavier matériel (#223) : une touche JUSQU'À SON EFFET (#589). Envoyée une fois, ⌘N s'est
/// perdu sous charge sur l'échantillon iPad, quatre fois (#474, #580, runs 48937522577 et
/// 49034540035) : la fenêtre n'avait pas encore le focus du clavier, et rien ne la rejouait. Hors
/// d'`Attente.swift` (près de 500 lignes) ; seul fichier où `typeKey` s'écrit nu —
/// `scripts/touchers_onglets.py` le refuse ailleurs. L'iPhone et l'iPad seuls : la montre n'a pas de
/// clavier.
extension XCUIApplication {
    /// `touche` (avec `modificateurs`), puis l'attente de `effet`, rejouée au plus `Attente.reprises`
    /// fois, chaque reprise au journal comme celle d'un toucher (« ↻ reprise du toucher n/N : … », le
    /// motif que lit `scripts/bilan_tests_ui.py`). Pour une touche IDEMPOTENTE seulement : ⌘N, la
    /// feuille ouverte, n'en ouvre pas une seconde.
    @MainActor
    func toucheClavier(
        _ touche: String, _ modificateurs: XCUIElement.KeyModifierFlags = [], jusqua effet: XCUIElement,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        jusqua(effet, ("toucher", self), file: file, line: line) {
            typeKey(touche, modifierFlags: modificateurs)
        }
    }
}
