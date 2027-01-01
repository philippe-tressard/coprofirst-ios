// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.92.3 (commit b015e9afe89930935eb337998d8e8b81462a41c6), pièce jointe openapi.json de la release (ObjetCree).

/// Ce que le contrat borne d'une fiche de « Matériel & clés », et que le client généré n'expose pas (#910).
enum LimitesMateriel {
    /// La quantité la plus large, celle d'un stock (`maximum` de `ObjetCree.quantite`).
    static let quantiteMax = 999
    /// Le nom (`maxLength` de `ObjetCree.libelle`).
    static let libelleMax = 120
    /// Le rangement (`maxLength` de `ObjetCree.rangement`).
    static let rangementMax = 200
    /// Le repère de l'étiquette (`maxLength` de `ObjetCree.repere`).
    static let repereMax = 20
    /// La note (`maxLength` de `ObjetCree.note`).
    static let noteMax = 1000
}
