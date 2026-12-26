// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

extension XCUIApplication {
    /// `zone` moins la barre de navigation du HAUT, pour ce qui n'en est pas (#499 : une pastille de
    /// périmètre dont le centre était passé dessous, touchée trois fois sans effet). La barre ne cache
    /// que si elle est au premier plan — un de ses boutons se touche : sous une feuille ou un menu, elle
    /// reste dans l'arbre (`Attente.masqueEnHaut`). Lue seulement pour un `cadre` assez haut pour passer
    /// dessous : ailleurs, aucune requête de plus (#780). `zoneUtile` retire les barres du bas.
    func sousLaBarreDuHaut(_ zone: CGRect, de element: XCUIElement, cadre: CGRect) -> CGRect {
        // La largeur de la FENÊTRE : sur l'iPad la zone est réduite à sa liste (`dansSaListe`), et une
        // feuille centrée descend plus bas. Elle ne se lit que pour un cadre assez haut.
        guard cadre.minY < Attente.basDesBarresDuHaut(largeur: Attente.fenetreLarge),
              cadre.minY < Attente.basDesBarresDuHaut(largeur: frame.width)
        else { return zone }
        var libre = zone
        for barre in navigationBars.allElementsBoundByIndex {
            let sienne = barre.frame
            if Attente.masqueEnHaut(
                cadre, barre: sienne,
                auPremierPlan: {
                    let bouton = barre.buttons.firstMatch
                    return bouton.exists && bouton.isHittable
                },
                membre: { porte(barre, element) }) {
                libre.origin.y = max(libre.minY, sienne.maxY)
                libre.size.height = max(0, zone.maxY - libre.minY)
            }
        }
        return libre
    }
}
