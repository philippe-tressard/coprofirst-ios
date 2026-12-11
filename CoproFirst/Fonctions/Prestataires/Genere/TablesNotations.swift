// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/notations.ts#ETATS, front/src/lib/notations.ts#PAR_ETAT, front/src/lib/notations.ts#SEUILS_DE_MOYENNE, front/src/lib/notations.ts#ETAT_AU_DELA (tables-clients.json), front/src/lib/notations.ts#POINTS_FORTS, front/src/lib/notations.ts#POINTS_FAIBLES, front/src/lib/notations.ts#FORME_COMMENTAIRE, front/src/lib/notations.ts#RENDU_COMMENTAIRE (tables-clients.json de v3.145.0, au-dessus du plancher) (tables-clients.json).
// swiftlint:disable line_length

/// La notation d'un prestataire, telle que le site l'écrit.
enum TablesNotations {
    /// Les états d'un avis, dans l'ordre du site (`ETATS`).
    static let etats = ["mauvais", "neutre", "excellent"]
    /// Le libellé de chaque état (`PAR_ETAT`).
    static var libelles: [String: String] {
        [
            "mauvais": Langue.texte("Mauvais"),
            "neutre": Langue.texte("Neutre"),
            "excellent": Langue.texte("Excellent"),
        ]
    }
    /// La classe de teinte de chaque état (`PAR_ETAT`).
    static let teintes: [String: String] = [
        "mauvais": "badge-red",
        "neutre": "badge-gray",
        "excellent": "badge-green",
    ]
    /// L'état d'une moyenne (`etatDeMoyenne`) : sous la borne, l'état — dans l'ordre.
    static let seuilsDeMoyenne: [(borne: Double, etat: String)] = [
        (2.5, "mauvais"),
        (4, "neutre"),
    ]
    /// Au-delà de la dernière borne.
    static let etatAuDela = "excellent"
    /// Les motifs à cocher, par nature (`POINTS_FORTS`, `POINTS_FAIBLES`) : la valeur enregistrée.
    static let pointsForts = ["délai respecté", "travail soigné", "pièces fournies", "interlocuteur réactif"]  // langue : compose le commentaire enregistré, pas un texte traduit
    static let pointsFaibles = ["retard", "travail à refaire", "facture contestée", "intervenant injoignable"]  // langue : compose le commentaire enregistré, pas un texte traduit
    /// Ce que la case de chaque motif affiche, dans la langue appliquée (#540).
    static var libellesMotifs: [String: String] {
        [
            "délai respecté": Langue.texte("délai respecté"),  // langue : la clé est le motif enregistré
            "travail soigné": Langue.texte("travail soigné"),  // langue : la clé est le motif enregistré
            "pièces fournies": Langue.texte("pièces fournies"),  // langue : la clé est le motif enregistré
            "interlocuteur réactif": Langue.texte("interlocuteur réactif"),  // langue : la clé est le motif enregistré
            "retard": Langue.texte("retard"),  // langue : la clé est le motif enregistré
            "travail à refaire": Langue.texte("travail à refaire"),  // langue : la clé est le motif enregistré
            "facture contestée": Langue.texte("facture contestée"),  // langue : la clé est le motif enregistré
            "intervenant injoignable": Langue.texte("intervenant injoignable"),  // langue : la clé est le motif enregistré
        ]
    }
    /// La forme de la phrase générée et du commentaire (`FORME_COMMENTAIRE`) : le début
    /// de chaque groupe, puis ses motifs joints par `entreMotifs`, puis `finDeGroupe` ;
    /// les groupes, joints par `entreGroupes` ; le texte libre suit après `avantLibre`.
    static let phraseForts = "Points forts : "  // langue : compose le commentaire enregistré, pas un texte traduit
    static let phraseFaibles = "Points faibles : "  // langue : compose le commentaire enregistré, pas un texte traduit
    static let entreMotifs = ", "
    static let finDeGroupe = "."
    static let entreGroupes = " "
    static let avantLibre = "\n"
    /// `RENDU_COMMENTAIRE` (#553) : ce que le rendu d'un avis traduit — la phrase reste
    /// enregistrée en français ; le texte libre se rend tel qu'il est écrit.
    static let renduTraduits: Set<String> = ["pointsFaibles", "pointsForts", "prefixeFaibles", "prefixeForts"]  // langue : les champs de la règle, pas des textes
    /// Le début de chaque groupe rendu dans la langue appliquée (sa clé : sans son espace finale).
    static var prefixesRendus: [String: String] {
        [
            "Points forts : ": Langue.texte("Points forts :"),  // langue : la clé est le début enregistré
            "Points faibles : ": Langue.texte("Points faibles :"),  // langue : la clé est le début enregistré
        ]
    }
}
// swiftlint:enable line_length
