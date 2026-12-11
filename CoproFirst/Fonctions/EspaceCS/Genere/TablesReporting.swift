// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/reporting.ts#TEINTE_AGE, front/src/lib/reporting.ts#MODES_SUIVI, front/src/lib/entretien-periodique.ts#ETATS_VISITE, front/src/lib/reporting.ts#MOTIFS_EVOLUTION, front/src/lib/reporting.ts#MOTIF_EVOLUTION_PAR_DEFAUT, front/src/lib/components/reporting/BarresCroisees.svelte@[data-teinte='*'] (tables-clients.json).

import SwiftUI

/// Ce que le site écrit du Reporting de l'Espace CS et que le contrat ne sert pas.
enum TablesReporting {
    /// La pastille de l'âge d'une affaire, selon son ancienneté servie (`TEINTE_AGE`).
    static let teintesAge: [String: String] = [
        "ancienne": "badge-red",
        "moyenne": "badge-orange",
        "recente": "badge-gray",
    ]
    /// Les modes du Suivi des affaires, dans l'ordre du site (`MODES_SUIVI`).
    static var modes: [(code: String, libelle: String)] {
        [
            ("suivi", Langue.texte("Suivi affaires")),
            ("entretien", Langue.texte("Suivi entretiens périodiques")),
            ("relance", Langue.texte("Relancer le syndic")),
        ]
    }
    /// L'état d'une visite d'entretien, calculé au serveur (`ETATS_VISITE`).
    static var etatsVisite: [String: LibelleTeinte] {
        [
            "realisee": LibelleTeinte(Langue.texte("Réalisée"), "badge-green"),
            "non_realisee": LibelleTeinte(Langue.texte("Non réalisée"), "badge-red"),
            "a_venir": LibelleTeinte(Langue.texte("À venir"), "badge-blue"),
            "a_planifier": LibelleTeinte(Langue.texte("À planifier"), "badge-orange"),
            "annulee": LibelleTeinte(Langue.texte("Annulée"), "badge-gray"),
        ]
    }
    /// Ce que le signal « a évolué » dit d'une affaire, selon le motif servi (`MOTIFS_EVOLUTION`).
    static var motifsEvolution: [String: String] {
        [
            "nouvelle": Langue.texte("Nouvelle affaire, jamais résumée"),
            "commentaire": Langue.texte("Nouvelle suite depuis le dernier résumé"),
            "etat": Langue.texte("Changement d’état depuis le dernier résumé"),
            "reponse": Langue.texte("Nouveau message depuis le dernier résumé"),
            "relance": Langue.texte("Relance envoyée depuis le dernier résumé"),
        ]
    }
    /// Un motif inconnu ou absent (`motifEvolution`).
    static var motifEvolutionParDefaut: String { Langue.texte("Du nouveau depuis le dernier résumé") }
    /// La couleur de chaque tranche d'une répartition, selon la teinte que le serveur
    /// lui choisit (`BarresCroisees.svelte`) : une couleur, un aplat ; deux, des hachures.
    static let tranches: [String: [CouleurDeTranche]] = [
        "s1": [.palette(\.serie1)],
        "s2": [.palette(\.serie2)],
        "s3": [.palette(\.serie3)],
        "s4": [.palette(\.serie4)],
        "s5": [.palette(\.serie5)],
        "s6": [.palette(\.serie6)],
        "s7": [.palette(\.serie7)],
        "s8": [.palette(\.serie8)],
        "autre": [.palette(\.textMuted)],
        "p1": [.palette(\.palier1)],
        "p2": [.palette(\.palier2)],
        "p3": [.palette(\.palier3)],
        "p4": [.palette(\.palier4)],
        "plusieurs": [.palette(\.palier2), .palette(\.neutreFond)],
    ]
}
