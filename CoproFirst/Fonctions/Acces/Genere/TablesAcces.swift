// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher), front/src/lib/types-acces.ts#STATUTS_ACCES, front/src/lib/types-acces.ts#TYPES_ACCES, front/src/lib/bail.ts#ETATS_BAIL, front/src/lib/bail.ts#TYPES_OBJET_BAIL, front/src/lib/bail.ts#STATUTS_OBJET_BAIL, front/src/lib/constats.ts#GRAVITES_CONSTAT (tables-clients.json).
// swiftlint:disable line_length

/// Ce que le site écrit de « Mes lots & accès » et que le contrat ne sert pas.
enum TablesAcces {
    /// Le descriptif de chaque onglet de la page `mon-lot` (texte du site, parfois HTML).
    static var descriptifs: [String: String] {
        [
            "lots": Langue.texte("Situation de vos lots dans la résidence : appartements, caves et parkings."),
            "badges": Langue.texte("Vos badges Vigik : ceux que vous détenez (tableau ci-dessous), vos demandes (bouton « + Nouvel accès », en haut à droite, pour obtenir un badge supplémentaire) et vos déclarations (bouton « + Déclarer un accès », pour signaler un badge que vous détenez déjà). <a href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge ou une télécommande ?</a>"),
            "telecommandes": Langue.texte("Vos télécommandes de parking : celles que vous détenez (tableau ci-dessous), vos demandes (bouton « + Nouvel accès », en haut à droite, pour obtenir une télécommande supplémentaire) et vos déclarations (bouton « + Déclarer un accès », pour signaler une télécommande que vous détenez déjà). <a href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge ou une télécommande ?</a>"),
            "location": Langue.texte("Suivi de vos baux, locataires et documents de gestion locative."),
            "fiche": Langue.texte("Vos informations réunies sur une seule page : coordonnées, lots, baux, badges, dossiers, participation et compte. Elle s’exporte en PDF."),
        ]
    }
    /// L'état d'un badge ou d'une télécommande (`STATUTS_ACCES`).
    static var statutsAcces: [String: LibelleTeinte] {
        [
            "actif": LibelleTeinte(Langue.texte("Actif"), "badge-green"),
            "suspendu": LibelleTeinte(Langue.texte("Suspendu"), "badge-orange"),
            "perdu": LibelleTeinte(Langue.texte("Perdu"), "badge-red"),
        ]
    }
    /// Les deux familles d'accès, dans l'ordre du site (`TYPES_ACCES`).
    static var typesAcces: [(code: String, libelle: String)] {
        [
            ("vigik", Langue.texte("🏷️ Badge Vigik")),
            ("telecommande", Langue.texte("📡 Télécommande parking")),
        ]
    }
    /// L'état d'un bail (`ETATS_BAIL`).
    static var statutsBail: [String: LibelleTeinte] {
        [
            "actif": LibelleTeinte(Langue.texte("Actif"), "badge-green"),
            "en_cours_sortie": LibelleTeinte(Langue.texte("En cours de sortie"), "badge-yellow"),
            "termine": LibelleTeinte(Langue.texte("Terminé"), "badge-gray"),
        ]
    }
    /// Le type d'un objet remis au locataire (`TYPES_OBJET_BAIL`).
    static var typesObjet: [String: String] {
        [
            "cle": Langue.texte("🔑 Clé"),
            "telecommande": Langue.texte("📡 Télécommande"),
            "vigik": Langue.texte("🏷️ Vigik"),
            "autre": Langue.texte("📦 Autre"),
        ]
    }
    /// Le statut d'un objet remis (`STATUTS_OBJET_BAIL`).
    static var statutsObjet: [String: LibelleTeinte] {
        [
            "en_possession": LibelleTeinte(Langue.texte("En possession"), "badge-green"),
            "rendu": LibelleTeinte(Langue.texte("Rendu"), "badge-blue"),
            "perdu": LibelleTeinte(Langue.texte("Perdu"), "badge-red"),
            "non_remis": LibelleTeinte(Langue.texte("Non remis"), "badge-gray"),
        ]
    }
    /// La gravité d'un constat sur un lot, du plus grave au moins grave (`GRAVITES_CONSTAT`).
    static var gravites: [(code: String, teinte: LibelleTeinte)] {
        [
            ("bloquant", LibelleTeinte(Langue.texte("Bloquant"), "badge-red")),
            ("inconnu", LibelleTeinte(Langue.texte("Inconnu"), "badge-gray")),
            ("avertissement", LibelleTeinte(Langue.texte("À savoir"), "badge-orange")),
            ("information", LibelleTeinte(Langue.texte("Information"), "badge-blue")),
        ]
    }
}
// swiftlint:enable line_length
