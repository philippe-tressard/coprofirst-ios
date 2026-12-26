// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La couleur d'une zone : des jetons de la palette, et au besoin un voile posé par-dessus le fond.
struct TeinteDuPlan {
    let fond: KeyPath<Palette, Color>
    let trait: KeyPath<Palette, Color>
    var voile: VoileDuPlan?
}

struct VoileDuPlan {
    let teinte: KeyPath<Palette, Color>
    /// Son opacité, de 0 à 1.
    let part: Double
}

struct PictogrammeDuPlan {
    /// Le nom Lucide (`Pictogrammes`).
    let icone: String
    let fond: KeyPath<Palette, Color>
}

/// La lecture des tables générées (`TablesPlan`), avec leurs replis.
enum TeintesDuPlan {
    /// Une teinte que la table ne connaît pas se peint en partie commune, comme sur le site.
    private static func teinte(_ nom: String) -> TeinteDuPlan {
        TablesPlan.teintes[nom] ?? TablesPlan.teintes["commune"] ?? TeinteDuPlan(fond: \.neutreFond, trait: \.textMuted)
    }

    /// Les couches du fond, de dessous en dessus.
    static func fonds(_ nom: String, _ palette: Palette) -> [Color] {
        let lue = teinte(nom)
        return [palette[keyPath: lue.fond]]
            + (lue.voile.map { [palette[keyPath: $0.teinte].opacity($0.part)] } ?? [])
    }

    static func trait(_ nom: String, _ palette: Palette) -> Color { palette[keyPath: teinte(nom).trait] }

    static func symbole(_ signe: String) -> String {
        Pictogrammes.symbole(TablesPlan.signes[signe]?.icone ?? "pin")
    }

    static func couleur(_ signe: String, _ palette: Palette) -> Color {
        TablesPlan.signes[signe].map { palette[keyPath: $0.fond] } ?? palette.text
    }
}
