// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

/// Un texte du plan : sa taille à l'écran, en points, et sa part maximale de la largeur vue — au
/// téléphone, le texte seul couvrirait la moitié du dessin.
enum TexteDePlan: Sendable {
    /// Le nom d'une zone.
    case zone
    /// Le numéro de mon lot, seul écrit dans « Mes lots ».
    case monLot

    var points: CGFloat { self == .zone ? Mise.textePlan : Mise.texteMonLot }
    var part: CGFloat { self == .zone ? 1.0 / 30 : 1.0 / 12 }
}

/// Le cadre visible d'un plan des lots (#747) : une VUE est un rectangle en mètres dans le CADRE servi.
/// Les mesures (zoom, tailles de texte) sont dans `Mise`.
enum GeometriePlan {
    static func zoom(_ vue: CGRect, dans cadre: CGRect) -> CGFloat { cadre.width / vue.width }

    /// La vue ne sort pas du cadre : on ne perd jamais le plan de vue.
    static func contenir(_ vue: CGRect, dans cadre: CGRect) -> CGRect {
        func borner(_ v: CGFloat, _ min: CGFloat, _ max: CGFloat) -> CGFloat {
            max < min ? (min + max) / 2 : Swift.min(max, Swift.max(min, v))
        }
        return CGRect(
            x: borner(vue.minX, cadre.minX, cadre.maxX - vue.width),
            y: borner(vue.minY, cadre.minY, cadre.maxY - vue.height),
            width: vue.width, height: vue.height)
    }

    /// Agrandit de `facteur` autour d'un point, qui reste sous le doigt.
    static func zoomer(_ vue: CGRect, de facteur: CGFloat, autour point: CGPoint, dans cadre: CGRect) -> CGRect {
        let vise = min(Mise.zoomPlanMax, max(1, zoom(vue, dans: cadre) * facteur))
        let k = cadre.width / vise / vue.width
        return contenir(
            CGRect(
                x: point.x - (point.x - vue.minX) * k, y: point.y - (point.y - vue.minY) * k,
                width: cadre.width / vise, height: cadre.height / vise),
            dans: cadre)
    }

    static func deplacer(_ vue: CGRect, de ecart: CGSize, dans cadre: CGRect) -> CGRect {
        contenir(vue.offsetBy(dx: ecart.width, dy: ecart.height), dans: cadre)
    }

    /// Combien de points fait un mètre : le dessin tient entier dans sa `place`.
    static func pointsParMetre(_ vue: CGRect, place: CGSize) -> CGFloat {
        min(place.width / vue.width, place.height / vue.height)
    }

    /// La taille d'un texte, en mètres, pour qu'il se lise pareil sur un étage et sur un sous-sol dix
    /// fois plus long ; `place` nulle avant la première mesure.
    static func enMetres(_ texte: TexteDePlan, vue: CGRect, place: CGSize) -> CGFloat {
        let plafond = vue.width * texte.part
        guard place.width > 0, place.height > 0 else { return plafond }
        return min(plafond, texte.points / pointsParMetre(vue, place: place))
    }

    /// Le plan entier, ou juste assez près de `centre` pour qu'un texte haut de `taille` mètres s'y lise :
    /// une place de parking dans un sous-sol de cent mètres.
    static func vueLisible(_ cadre: CGRect, centre: CGPoint, taille: CGFloat, place: CGSize) -> CGRect {
        let points = taille * pointsParMetre(cadre, place: place)
        guard points > 0, points < Mise.textePlanLisible else { return cadre }
        let facteur = min(Mise.zoomPlanOuverture, Mise.textePlanLisible / points)
        return zoomer(cadre, de: facteur, autour: centre, dans: cadre)
    }

    /// La forme d'un lot demandé, vue d'assez près : environ un sixième de la largeur, jamais plus de
    /// `zoomPlanOuverture` ; une forme déjà grande laisse le plan entier.
    static func vueSur(_ points: [CGPoint], centre: CGPoint, dans cadre: CGRect) -> CGRect {
        let abscisses = points.map(\.x), ordonnees = points.map(\.y)
        let cote = max(
            (abscisses.max() ?? 0) - (abscisses.min() ?? 0), (ordonnees.max() ?? 0) - (ordonnees.min() ?? 0))
        let facteur = cote > 0 ? min(Mise.zoomPlanOuverture, cadre.width / (cote * 6)) : 1
        return facteur > 1 ? zoomer(cadre, de: facteur, autour: centre, dans: cadre) : cadre
    }

    /// La barre d'échelle, en mètres : la plus longue des longueurs rondes qui tient au tiers de la largeur.
    static func barreDEchelle(largeur: CGFloat) -> Int {
        [20, 10, 5, 2].first { CGFloat($0) <= largeur / 3 } ?? 1
    }
}
