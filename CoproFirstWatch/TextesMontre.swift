// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes de la montre, écrits une fois — ceux du périmètre arrêté dans #226, que la
/// montre Wear OS reprend (« l'iPhone » y devient « le téléphone »). « Urgent » est celui de
/// la cloche de l'iPhone (`TextesNotifications`). Ils suivent la langue de l'appareil (#540).
enum TextesMontre {
    static var nonReliee: String { Langue.texte("Ouvrez CoproFirst sur l'iPhone pour relier la montre") }
    static var aucuneAlerte: String { Langue.texte("Aucune alerte") }
    static var dejaLues: String { Langue.texte("Déjà lues") }
    static var repliees: String { Langue.texte("Repliées") }
    static var depliees: String { Langue.texte("Dépliées") }
    static var chargement: String { Langue.texte("Chargement des alertes") }
    static var injoignable: String { Langue.texte("La résidence ne répond pas") }
    static var reessayer: String { Langue.texte("Réessayer") }
    static var nonLue: String { Langue.texte("Non lue") }

    // Le widget (#226), comme la tuile et la complication de Wear OS.
    static var widgetNom: String { Langue.texte("Alertes") }
    static var widgetDescription: String {
        Langue.texte("Le nombre de nouvelles alertes de la résidence, sans leur contenu")
    }
    static var complicationNonLu: String { Langue.texte("CoproFirst, nouvelles alertes") }
    static let complicationRien = "CoproFirst"

    static func nouvellesAlertes(_ nombre: Int) -> String {
        let affiche = FormatsDuSite.nombre(nombre)
        return nombre == 1 ? Langue.texte("1 nouvelle alerte") : Langue.texte("\(affiche) nouvelles alertes")
    }

    static func dontUrgentes(_ nombre: Int) -> String {
        let affiche = FormatsDuSite.nombre(nombre)
        return nombre == 1 ? Langue.texte("dont 1 urgente") : Langue.texte("dont \(affiche) urgentes")
    }
}
