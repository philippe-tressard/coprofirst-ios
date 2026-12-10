// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/saisie-affaire.ts (OPTIONS_SAISIE, LIBELLE_MODE) et entites/ticket.ts (TICKET) ; api/app/utils/saisie_affaire.py#MODES (constantes-clients.json).

/// La saisie d'une affaire, Essentielle ou Complète : ce que le contrat ne sert pas.
enum TablesSaisie {
    /// Les choix du Profil, dans l'ordre du site : les modes que le serveur ENREGISTRE
    /// (`MODES`) — « Selon mon rôle » n'en est pas un (coprofirst#2615).
    static var options: [OptionSaisie] {
        [
            OptionSaisie(
                code: "essentielle",
                libelle: Langue.texte("Essentielle"),
                detail: Langue.texte("Les champs qu’il faut, rien de plus")),
            OptionSaisie(
                code: "complete",
                libelle: Langue.texte("Complète"),
                detail: Langue.texte("Toutes les sections, pour qualifier et suivre")),
        ]
    }
    /// La phrase discrète du formulaire (`LIBELLE_MODE`).
    static var libellesMode: [String: String] {
        [
            "essentielle": Langue.texte("Saisie essentielle"),
            "complete": Langue.texte("Saisie complète"),
        ]
    }
    /// Les sections d'une affaire, dans l'ordre du cadre (`TICKET`) : le vocabulaire de
    /// `sections_essentielles`.
    static let sectionsAffaire: [String] = [
        "titre",
        "nature",
        "equipement",
        "suivi",
        "quand",
        "intervenant",
        "perimetre",
        "description",
        "pieces_jointes",
        "affaires_liees",
        "au_nom_de",
        "destinataires",
        "mise_en_avant",
        "diffusion",
    ]
}
