// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

extension XCUIApplication {
    /// L'élément amené par le bas, borné par la PAGE et non par un compte : on glisse tant qu'elle
    /// bouge. Une liste ne pose pas ce qui est loin, son cadre ne dit donc pas la distance ; et en
    /// très grand texte, quarante glissés (dix écrans) s'arrêtaient avant le bas du Profil (PR #855,
    /// quand « Vos droits » s'est allongé, #854). `false` : la page est au bout, ou ne défile pas.
    @discardableResult
    func amenerAuBout(_ element: XCUIElement) -> Bool {
        _ = element.sonde()
        let fenetre = windows.firstMatch
        var avant: [String] = [], immobiles = 0
        while !(element.exists && element.isHittable) {
            let vu = reperes()
            immobiles = vu == avant ? immobiles + 1 : 0
            // Trois fois la même page : un glissé perdu sous la charge ne l'arrête pas.
            guard immobiles < 3 else { return false }
            avant = vu
            let vers = fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            fenetre.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: vers)
        }
        return true
    }

    /// Ce que la fenêtre montre, et à quelle hauteur : cela ne change plus quand la page est au bout.
    private func reperes() -> [String] {
        var pile: [any XCUIElementSnapshot] = (try? windows.firstMatch.snapshot()).map { [$0] } ?? []
        var vus: [String] = []
        while let element = pile.popLast() {
            if !element.label.isEmpty { vus.append("\(element.label)@\(Int(element.frame.minY))") }
            pile.append(contentsOf: element.children)
        }
        return vus
    }
}
