// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

extension XCUIApplication {
    /// `amener` (Gestes.swift), arrivé quand `arrive` le dit (l'élément existe en plus). Un élément caché par la
    /// barre du haut est AU-DESSUS, et le contenu descend d'un glissé parti sous elle (#499).
    @discardableResult
    func amener(_ element: XCUIElement, essais: Int, jusqua arrive: () -> Bool) -> Bool {
        _ = element.sonde()
        let fenetre = windows.firstMatch, cadre = element.exists ? element.frame : nil
        let haut = cadre.map { sousLaBarreDuHaut(fenetre.frame, de: element, cadre: $0).minY }
        let trajet = Attente.defilement(cadre, fenetre: fenetre.frame, haut: haut, essais: essais)
        // Arrivé dans un sens, l'autre n'est pas tenté : `repeter` rend `true`.
        for remonte in [trajet.remonte, !trajet.remonte] {
            let glisse = remonte
                ? Attente.retour(
                    sous: barreAuPremierPlan(a: fenetre.frame.minX + trajet.colonne * fenetre.frame.width),
                    fenetre: fenetre.frame, glisses: trajet.glisses)
                : Attente.Glisse(depart: 0.5, arrivee: 0.25, fois: trajet.glisses)
            let atteint = Attente.repeter(auPlus: glisse.fois, tantQue: !(element.exists && arrive())) {
                let vers = fenetre.coordinate(withNormalizedOffset: CGVector(dx: trajet.colonne, dy: glisse.arrivee))
                fenetre.coordinate(withNormalizedOffset: CGVector(dx: trajet.colonne, dy: glisse.depart))
                    .press(forDuration: 0.05, thenDragTo: vers)
            }
            if atteint { break }
        }
        return element.exists
    }

    /// La barre de navigation au premier plan à cette abscisse : celle d'une feuille plutôt que celle de la page
    /// qu'elle couvre. `nil` si aucune ne se touche.
    private func barreAuPremierPlan(a abscisse: CGFloat) -> CGRect? {
        navigationBars.allElementsBoundByIndex
            .first { ($0.frame.minX..<$0.frame.maxX).contains(abscisse) && auPremierPlan($0) }?.frame
    }

    /// Une barre est au premier plan si un de ses boutons se touche : sous une feuille ou un menu, elle reste
    /// dans l'arbre.
    private func auPremierPlan(_ barre: XCUIElement) -> Bool {
        let bouton = barre.buttons.firstMatch
        return bouton.exists && bouton.isHittable
    }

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
                cadre, barre: sienne, auPremierPlan: { auPremierPlan(barre) },
                membre: { porte(barre, element) }) {
                libre.origin.y = max(libre.minY, sienne.maxY)
                libre.size.height = max(0, zone.maxY - libre.minY)
            }
        }
        return libre
    }
}
