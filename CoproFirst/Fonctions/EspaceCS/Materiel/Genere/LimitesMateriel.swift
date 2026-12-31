// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), pièce jointe openapi.json de la release v4.79.0 (ObjetCree, au-dessus du plancher : porte materielEtCles).

/// Ce que le contrat borne d'une fiche de « Matériel & clés », et que le client généré n'expose pas (#910).
enum LimitesMateriel {
    /// Les exemplaires identiques sous un seul repère (`maximum` de `ObjetCree.quantite`).
    static let quantiteMax = 99
    /// Le nom (`maxLength` de `ObjetCree.libelle`).
    static let libelleMax = 120
    /// Le rangement (`maxLength` de `ObjetCree.rangement`).
    static let rangementMax = 200
    /// Le repère de l'étiquette (`maxLength` de `ObjetCree.repere`).
    static let repereMax = 20
    /// La note (`maxLength` de `ObjetCree.note`).
    static let noteMax = 1000
}
