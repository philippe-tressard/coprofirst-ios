// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Ce qui s'affiche pour une valeur servie que l'app ne connaît pas encore — une
/// installation plus récente l'a ajoutée (#444) : une phrase lisible, JAMAIS le code
/// (« en_revue »). La phrase de l'Android (coprofirst-android#424, « État à voir sur le
/// site »), déclinée par nature de valeur (#449). Une table de libellés se lit par
/// `libelle(_:dans:repli:)`, jamais `table[code] ?? code` (`scripts/verifier-replis.py`).
enum ReplisServis {
    static var etat: String { Langue.texte("État à voir sur le site") }
    static var statut: String { Langue.texte("Statut à voir sur le site") }
    static var role: String { Langue.texte("Rôle à voir sur le site") }
    static var type: String { Langue.texte("Type à voir sur le site") }
    static var categorie: String { Langue.texte("Catégorie à voir sur le site") }
    /// Une valeur d'une autre nature (gravité, équipement, tâche…).
    static var valeur: String { Langue.texte("À voir sur le site") }

    /// Le libellé de `code` dans `table`, sinon la phrase de repli.
    static func libelle(_ code: String, dans table: [String: String], repli: String) -> String {
        table[code] ?? repli
    }
}
