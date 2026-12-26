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
            for couche in TeintesDuPlan.fonds(zone.teinte, palette) {
                contexte.fill(repere.trace(zone.points), with: .color(couche))
            }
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

    /// Le mot d'un signe (« Sortie »).
    private func ecrire(
        _ mot: String, au point: CGPoint, taille: CGFloat, couleur: Color, _ contexte: inout GraphicsContext
    ) {
        contexte.draw(
            Text(verbatim: mot).font(.system(size: taille, weight: .semibold)).foregroundStyle(couleur), at: point)
    }

    private func signes(_ contexte: inout GraphicsContext) {
        let metres = GeometriePlan.enMetres(.zone, vue: repere.vue, place: repere.place)
        let diametre = metres * repere.pointsParMetre
        for signe in etage.signes.ecartes(de: metres * 1.1) {
            let centre = repere.ecran(signe.point)
            let pastille = CGRect(
                x: centre.x - diametre / 2, y: centre.y - diametre / 2, width: diametre, height: diametre)
            let couleur = TeintesDuPlan.couleur(signe.nature, palette)
            contexte.fill(Path(ellipseIn: pastille), with: .color(couleur))
            contexte.stroke(Path(ellipseIn: pastille), with: .color(palette.surPlein), lineWidth: 1.5)
            // Une copie du contexte : la rotation d'une flèche ne tourne qu'elle.
            var tourne = contexte
            tourne.translateBy(x: centre.x, y: centre.y)
            tourne.rotate(by: .degrees(Double(signe.angle ?? 0)))
            var image = tourne.resolve(Image(systemName: TeintesDuPlan.symbole(signe.nature)))
            image.shading = .color(palette.surPlein)
            let cote = diametre * 0.56
            tourne.draw(image, in: CGRect(x: -cote / 2, y: -cote / 2, width: cote, height: cote))
            if let mot = signe.texte {
                // Du côté que la flèche ne montre pas.
                let sens: CGFloat = signe.angle == 180 ? -1 : 1
                let place = CGPoint(x: centre.x, y: centre.y + sens * diametre * 1.15)
                ecrire(mot, au: place, taille: diametre, couleur: couleur, &contexte)
            }
        }
    }
}
