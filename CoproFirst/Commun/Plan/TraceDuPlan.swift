// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce que le dessin peint : les fonds, puis par-dessus les traits, les portes, les noms, les entrées et les signes.
struct TraceDuPlan {
    let etage: EtagePlan
    /// Les pièces en valeur.
    let allumees: [ZoneDuPlan]
    let repere: RepereDuPlan
    let palette: Palette

    func fonds(_ contexte: inout GraphicsContext) {
        for contour in etage.contours {
            contexte.stroke(repere.trace(contour), with: .color(palette.text), lineWidth: 2)
        }
        for zone in etage.zones {
            contexte.fill(repere.trace(zone.points), with: .color(TeintesDuPlan.fond(zone.teinte, palette)))
        }
    }

    func dessus(_ contexte: inout GraphicsContext) {
        for zone in etage.zones {
            contexte.stroke(
                repere.trace(zone.points), with: .color(TeintesDuPlan.trait(zone.teinte, palette)), lineWidth: 1)
        }
        for zone in allumees {
            contexte.stroke(repere.trace(zone.points), with: .color(palette.text), lineWidth: 1.5)
        }
        for seuil in allumees.flatMap(\.seuils) {
            contexte.stroke(repere.trace(seuil, ferme: false), with: .color(palette.danger), lineWidth: 4)
        }
        for zone in etage.zones where !zone.libelle.isEmpty { nom(zone, &contexte) }
        for entree in etage.entrees { fleche(entree, &contexte) }
        signes(&contexte)
    }

    /// Le nom d'une zone, réduit pour tenir dans sa forme ; illisible, il se tait jusqu'au zoom.
    private func nom(_ zone: ZoneDuPlan, _ contexte: inout GraphicsContext) {
        let mien = allumees.contains { $0.id == zone.id }
        let voulu = GeometriePlan.enMetres(mien ? .monLot : .zone, vue: etage.cadre, place: repere.place)
        let boite = repere.cadre(zone.points)
        let taille = min(
            voulu * repere.pointsParMetre, boite.width / (0.62 * CGFloat(zone.libelle.count)), boite.height * 0.7)
        guard taille >= 6 else { return }
        contexte.draw(
            Text(verbatim: zone.libelle).font(.system(size: taille, weight: .semibold))
                .foregroundStyle(mien ? palette.surPlein : palette.text),
            at: repere.ecran(zone.centre))
    }

    private func fleche(_ entree: EntreeDuPlan, _ contexte: inout GraphicsContext) {
        let (depuis, vers) = (repere.ecran(entree.depuis), repere.ecran(entree.vers))
        let angle = atan2(vers.y - depuis.y, vers.x - depuis.x)
        let pointe: CGFloat = entree.aCeNiveau ? 10 : 6
        var chemin = Path()
        chemin.move(to: depuis)
        chemin.addLine(to: vers)
        for aile in [angle + .pi * 0.8, angle - .pi * 0.8] {
            chemin.move(to: vers)
            chemin.addLine(to: CGPoint(x: vers.x + cos(aile) * pointe, y: vers.y + sin(aile) * pointe))
        }
        contexte.stroke(
            chemin, with: .color(entree.aCeNiveau ? palette.danger : palette.textMuted),
            lineWidth: entree.aCeNiveau ? 3 : 1.5)
    }

    private func signes(_ contexte: inout GraphicsContext) {
        let metres = GeometriePlan.enMetres(.zone, vue: repere.vue, place: repere.place)
        let diametre = metres * repere.pointsParMetre
        for signe in etage.signes.ecartes(de: metres * 1.1) {
            let centre = repere.ecran(signe.point)
            let pastille = CGRect(
                x: centre.x - diametre / 2, y: centre.y - diametre / 2, width: diametre, height: diametre)
            contexte.fill(Path(ellipseIn: pastille), with: .color(palette.text))
            var image = contexte.resolve(Image(systemName: TeintesDuPlan.symbole(signe.nature)))
            image.shading = .color(palette.surface)
            contexte.draw(image, in: pastille.insetBy(dx: diametre * 0.22, dy: diametre * 0.22))
        }
    }
}
