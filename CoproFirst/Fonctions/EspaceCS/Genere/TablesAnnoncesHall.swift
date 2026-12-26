// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.44.0 (commit 94624c6741391b661a945b75d62660a85d4fce84), front/src/lib/annonces-hall.ts#AH_FORMATS (tables-clients.json).

/// Ce que le site écrit des Annonces Hall de l'Espace CS et que le contrat ne sert pas.
enum TablesAnnoncesHall {
    /// Les formats qu'on peut demander pour une affiche (`AH_FORMATS`).
    static var formats: [(code: String, libelle: String)] {
        [
            ("auto", Langue.texte("Auto")),
            ("a4", "A4"),
            ("a5", "A5"),
            ("a6", "A6"),
            ("a7", "A7"),
        ]
    }
}
