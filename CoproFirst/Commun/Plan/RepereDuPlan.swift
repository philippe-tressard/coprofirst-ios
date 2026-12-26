// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Des mètres du plan aux points de l'écran : la vue demandée, centrée dans la place.
struct RepereDuPlan {
    let vue: CGRect
    let place: CGSize

    var pointsParMetre: CGFloat { max(GeometriePlan.pointsParMetre(vue, place: place), 0.001) }

    private var marge: CGSize {
        CGSize(
            width: (place.width - vue.width * pointsParMetre) / 2,
            height: (place.height - vue.height * pointsParMetre) / 2)
    }

    func ecran(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: marge.width + (point.x - vue.minX) * pointsParMetre,
            y: marge.height + (point.y - vue.minY) * pointsParMetre)
    }

    func metres(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: vue.minX + (point.x - marge.width) / pointsParMetre,
            y: vue.minY + (point.y - marge.height) / pointsParMetre)
    }

    func trace(_ points: [CGPoint], ferme: Bool = true) -> Path {
        Path { chemin in
            chemin.addLines(points.map(ecran))
            if ferme { chemin.closeSubpath() }
        }
    }

    func cadre(_ points: [CGPoint]) -> CGRect { trace(points).boundingRect }
}
