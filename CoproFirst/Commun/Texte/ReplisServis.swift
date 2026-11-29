// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Ce qui s'affiche pour une valeur servie que l'app ne connaît pas encore — une
/// installation plus récente l'a ajoutée (#444) : une phrase lisible, JAMAIS le code
/// (« en_revue »). La phrase de l'Android (coprofirst-android#424, « État à voir sur le
/// site »), déclinée par nature de valeur (#449). Une table de libellés se lit par
/// `libelle(_:dans:repli:)`, jamais `table[code] ?? code` (`scripts/verifier-replis.py`).
enum ReplisServis {
    static let etat = "État à voir sur le site"
    static let statut = "Statut à voir sur le site"
    static let role = "Rôle à voir sur le site"
    static let type = "Type à voir sur le site"
    static let categorie = "Catégorie à voir sur le site"
    /// Une valeur d'une autre nature (gravité, équipement, tâche…).
    static let valeur = "À voir sur le site"

    /// Le libellé de `code` dans `table`, sinon la phrase de repli.
    static func libelle(_ code: String, dans table: [String: String], repli: String) -> String {
        table[code] ?? repli
    }
}
