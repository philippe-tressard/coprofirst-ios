// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

#if DEBUG
/// Une « photo » de l'API simulée : un aplat de la charte, choisi par le chemin, et un
/// pictogramme. L'iPhone la sert pour un fichier de `/uploads/` (`ServiceSimule`), l'écran de
/// hall pour les photos du Fil (#429) — une seule fabrique, aucune image embarquée.
enum PhotoDessinee {
    /// Le paysage d'un téléphone, sauf demande de l'écran de hall (#928 : portrait, panorama).
    static func jpeg(_ chemin: String, taille: CGSize = CGSize(width: 640, height: 480)) -> Data {
        let teintes = [Palette.seine.filIndigoFond, Palette.seine.filCyanFond, Palette.seine.infoFond]
        let teinte = UIColor(teintes[chemin.unicodeScalars.reduce(0) { $0 + Int($1.value) } % teintes.count])
        let cadre = CGRect(origin: .zero, size: taille)
        let image = UIGraphicsImageRenderer(size: taille).image { contexte in
            teinte.setFill()
            contexte.fill(cadre)
            let symbole = UIImage(systemName: "drop.fill")?.withTintColor(UIColor(Palette.seine.primary))
            symbole?.draw(in: CGRect(x: cadre.midX - 60, y: cadre.midY - 60, width: 120, height: 120))
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }
}
#endif
