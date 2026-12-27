// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le NOMBRE DE SUITES d'un dossier, sur sa carte repliée (coprofirst#3853, maquette B
/// « Gouttière », arbitrage n° 95 du site) : horloge, nombre en gras, « suite(s) », à la
/// teinte de la carte — `SuitesGouttiere.svelte`. La carte du Fil (`CarteDuFil`, sous la
/// vignette d'échéance) et celle des Dossiers (`EnTeteDeCarte`, sur la ligne du classement)
/// la partagent.
///
/// 🔴 Le nombre n'est PAS compté ici : le serveur le sert pour CE lecteur (`nombre_suites`,
/// `utils/nombre_suites` : les évolutions hors synthèse, moins celles des auteurs masqués).
/// Zéro, absent (installation antérieure) ou illisible : rien n'est rendu.
///
/// Une pastille d'UNE ligne : sur trois étages elle grandissait la carte (constaté à l'écran
/// par le site). Elle ne grandit pas sans fin aux tailles d'accessibilité — le compte se lit
/// aussi dans le libellé vocal de la carte (`TextesSuites.enClair`).
struct PastilleSuites: View {
    let nombre: Int
    /// La teinte de la carte (`--nature-fort` du site, `--color-primary` à défaut).
    let teinte: Color
    /// Pour un test, qui ne touche pas la langue de l'app ; la langue appliquée sinon.
    var langue: Langue?

    var body: some View {
        if TextesSuites.aMontrer(nombre) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Image(systemName: "clock")
                    .font(.caption2.weight(.semibold))
                Text(FormatsDuSite.nombre(nombre))
                    .font(.footnote.weight(.bold))
                    .monospacedDigit()
                Text(TextesSuites.mot(nombre, dans: langue))
                    .font(.caption.weight(.semibold))
            }
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(teinte)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(teinte.opacity(0.1), in: .rect(cornerRadius: Mise.rayonTuile, style: .continuous))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TextesSuites.titre)
            .accessibilityValue(TextesSuites.enClair(nombre))
        }
    }
}

/// Les mots de la pastille, écrits une fois (clés du site : `suite`, `suites`, `Suites du
/// dossier`, `front/tables-clients.json` 1.42.0).
enum TextesSuites {
    /// Rien sans au moins une suite servie.
    static func aMontrer(_ nombre: Int) -> Bool { nombre > 0 }

    /// « suite », « suites » — accordé au nombre, comme `tn('suite', 'suites', n)` du site.
    static func mot(_ nombre: Int, dans langue: Langue? = nil) -> String {
        nombre == 1 ? Langue.texte("suite", dans: langue) : Langue.texte("suites", dans: langue)
    }

    /// Ce que VoiceOver lit dans le libellé de la carte : « 3 suites », « 1 follow-up ».
    static func enClair(_ nombre: Int) -> String { "\(FormatsDuSite.nombre(nombre)) \(mot(nombre))" }

    /// Le titre de la pastille (`title` du site) : la pastille seule le dit à VoiceOver.
    static var titre: String { Langue.texte("Suites du dossier") }
}
