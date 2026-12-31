// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher), front/src/lib/delegations.ts#STATUTS_DELEGATION (tables-clients.json).
// swiftlint:disable line_length

/// Ce que le site écrit des « Délégations aidant » et que le contrat ne sert pas.
enum TablesDelegations {
    /// Le descriptif de la page (`pages-roles.ts`) : ce qu'une délégation permet.
    static var descriptif: String { Langue.texte("Gestion des accès délégués pour les proches aidants : un proche peut consulter à votre place ce qui vous est adressé, sans pouvoir agir en votre nom ni que cela constitue une procuration d'assemblée générale.") }
    /// L'état d'une délégation (`STATUTS_DELEGATION`).
    static var statuts: [String: LibelleTeinte] {
        [
            "en_attente": LibelleTeinte(Langue.texte("En attente"), "badge-orange"),
            "active": LibelleTeinte(Langue.texte("Active"), "badge-green"),
            "revoquee": LibelleTeinte(Langue.texte("Révoquée"), "badge-red"),
            "expiree": LibelleTeinte(Langue.texte("Expirée"), "badge-gray"),
        ]
    }
}
// swiftlint:enable line_length
