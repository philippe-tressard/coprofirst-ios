// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes de la cloche, écrits une fois — ceux du site (`notifications/+page.svelte`).
/// L'iPhone et la montre les lisent ici (#226).
enum TextesNotifications {
    static var titre: String { Langue.texte("Notifications") }
    static var aujourdhui: String { Langue.texte("Aujourd'hui") }
    static var hier: String { Langue.texte("Hier") }
    static var anciennes: String { Langue.texte("Plus anciennes") }
    static var toutMarquerLu: String { Langue.texte("Tout marquer lu") }
    static var marquerLu: String { Langue.texte("Marquer lu") }
    /// L'indication VoiceOver d'une alerte qui s'ouvre (#809).
    static var ouvrir: String { Langue.texte("Ouvre ce dont parle la notification") }
    static var urgent: String { Langue.texte("Urgent") }
    static var vide: String { Langue.texte("Aucune notification") }
    static var videDetail: String { Langue.texte("Vous êtes à jour !") }
    static var confirmerTitre: String { Langue.texte("Supprimer définitivement") }
    static var supprimer: String { Langue.texte("Supprimer") }
    static var supprimerLues: String { Langue.texte("Supprimer les lues") }
    static var luesSupprimees: String { Langue.texte("Notifications lues supprimées") }
    static var modifier: String { Langue.texte("Modifier") }
    static var terminer: String { Langue.texte("OK") }
    static var toutSelectionner: String { Langue.texte("Tout sélectionner") }
    static var toutDeselectionner: String { Langue.texte("Tout désélectionner") }

    /// « Supprimer », puis « Supprimer (3) » dès qu'une sélection existe.
    static func supprimerSelection(_ nombre: Int) -> String {
        nombre == 0 ? supprimer : "\(supprimer) (\(nombre))"
    }

    /// « 1 non lue », « 3 non lues ».
    static func nonLues(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("\(String(nombre)) non lues") : Langue.texte("\(String(nombre)) non lue")
    }

    /// Une sélection interrompue en route (#118) : ce qui est parti, ce qui demeure —
    /// « 500 notifications sur 1200 ont été supprimées ; les 700 autres sont toujours là. »
    static func suppressionInterrompue(_ parties: Int, sur total: Int) -> String {
        let (fait, sur, reste) = (String(parties), String(total), String(total - parties))
        // Une phrase entière par cas (#540) : ce qui est parti (une, plusieurs), ce qui demeure.
        switch (parties > 1, total - parties > 1) {
        case (true, true):
            return Langue.texte(
                "\(fait) notifications sur \(sur) ont été supprimées ; les \(reste) autres sont toujours là.")
        case (true, false):
            return Langue.texte(
                "\(fait) notifications sur \(sur) ont été supprimées ; la dernière est toujours là.")
        case (false, true):
            return Langue.texte(
                "\(fait) notification sur \(sur) a été supprimée ; les \(reste) autres sont toujours là.")
        case (false, false):
            return Langue.texte(
                "\(fait) notification sur \(sur) a été supprimée ; la dernière est toujours là.")
        }
    }
}
