// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

extension [SigneDuPlan] {
    /// Deux pastilles ne se recouvrent pas (`ecarter`, coprofirst#4019) : chacune d'un `diametre` en mètres.
    func ecartes(de diametre: CGFloat) -> [SigneDuPlan] {
        var points = map(\.point)
        // Écarter une paire peut en rapprocher une autre : quelques passes y suffisent.
        for _ in 0..<20 {
            var bouge = false
            for i in points.indices {
                for j in points.indices where j > i {
                    let dx = points[j].x - points[i].x
                    let dy = points[j].y - points[i].y
                    let ecart = hypot(dx, dy)
                    if ecart >= diametre * 0.999 { continue }
                    let (ux, uy) = ecart > 0 ? (dx / ecart, dy / ecart) : (1, 0)
                    let pas = (diametre - ecart) / 2
                    points[i] = CGPoint(x: points[i].x - ux * pas, y: points[i].y - uy * pas)
                    points[j] = CGPoint(x: points[j].x + ux * pas, y: points[j].y + uy * pas)
                    bouge = true
                }
            }
            if !bouge { break }
        }
        return zip(self, points).map { signe, point in
            var ecarte = signe
            ecarte.point = point
            return ecarte
        }
    }
}
