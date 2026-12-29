// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.60.1 (commit 33959027c64924ad496687ab7982a438f23afe7b), front/src/lib/tickets-categories.ts, kanban.ts, tickets.ts, styles/normes.css.
// swiftlint:disable line_length

import SwiftUI

/// Ce que le site écrit des affaires et que le contrat ne sert pas.
enum TablesAffaires {
    /// Les natures d'une affaire, dans l'ordre du filtre — `NATURES`.
    static var natures: [NatureAffaire] {
        [
            NatureAffaire(
                code: "actualite",
                libelle: Langue.texte("Actualité"),
                abrege: "ACTU.",
                emoji: "📰",
                icone: "newspaper",
                badge: "badge-blue"),
            NatureAffaire(
                code: "calendrier",
                libelle: Langue.texte("Calendrier"),
                abrege: "CAL.",
                emoji: "📅",
                icone: "calendar-days",
                badge: "badge-purple"),
            NatureAffaire(
                code: "activite",
                libelle: Langue.texte("Dossier"),
                abrege: "DOSS.",
                emoji: "🛠️",
                icone: "wrench",
                badge: "badge-orange"),
        ]
    }
    /// La teinte de chaque colonne du Kanban, par son code (`KANBAN_COLS`) — les colonnes
    /// elles-mêmes sont SERVIES (`GET /tickets/referentiels`).
    static let teintesKanban: [String: KeyPath<Palette, Color> & Sendable] = [
        "ag": \.kanbanAg,
        "cs": \.kanbanCs,
        "syndic": \.kanbanSyndic,
        "fournisseur": \.kanbanFournisseur,
        "termine": \.kanbanTermine,
        "annule": \.kanbanAnnule,
    ]
    /// Ce qu'une colonne vide affiche (`MOT_COLONNE_VIDE`).
    static var colonneVide: String { Langue.texte("Aucun dossier") }
    /// Des statuts que le filtre « Suivi » réunit sous une option (`GROUPES_SUIVI`).
    static var groupesDeSuivi: [GroupeDeSuivi] {
        [
            GroupeDeSuivi(code: "en_cours", libelle: Langue.texte("En cours"), statuts: ["en_ag", "en_cours", "chez_prestataire", "a_confirmer"]),
        ]
    }
    /// La catégorie d'une actualité (`CATEGORIE_ACTUALITE`).
    static let categorieActualite = "actualite"
}
// swiftlint:enable line_length
