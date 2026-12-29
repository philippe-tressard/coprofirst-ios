// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un dossier en stand-by (coprofirst#4298, #879) : la pastille grise « Stand-by jusqu’au 15 janv. 2027 » du
/// site (`PastillesAffaire.svelte`), son « ⏸ » rendu par le symbole du système. Le jour est SERVI
/// (`stand_by_reprise`), et seulement tant qu'il est à venir : rien hors d'une pause, ni d'une installation
/// qui ne le sert pas. Sur la carte du Fil, celle des Dossiers et la fiche.
struct PastilleStandBy: View {
    let reprise: String?
    @Environment(\.palette) private var palette

    var body: some View {
        if let reprise {
            let (texte, fond) = PastilleTeinte.teintes("badge-gray")
            HStack(spacing: 4) {
                Image(systemName: "pause.fill")
                Text(TextesStandBy.jusquAu(reprise))
            }
            .font(.caption2.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .foregroundStyle(palette[keyPath: texte])
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(palette[keyPath: fond], in: .capsule)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TextesStandBy.jusquAu(reprise))
        }
    }
}

/// Les mots du stand-by, ceux du site (`CaseStandBy.svelte`, `PastillesAffaire.svelte`), écrits une fois.
enum TextesStandBy {
    static var enPause: String { Langue.texte("En stand-by") }
    static var reprise: String { Langue.texte("Date de reprise") }

    /// « Stand-by jusqu’au 15 janv. 2027 » : la pastille, et ce que VoiceOver ajoute à une carte.
    static func jusquAu(_ jour: String) -> String {
        Langue.texte("Stand-by jusqu’au \(FormatsDuSite.date(jour))")
    }
}
