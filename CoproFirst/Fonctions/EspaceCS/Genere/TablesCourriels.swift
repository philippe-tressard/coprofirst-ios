// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.92.3 (commit b015e9afe89930935eb337998d8e8b81462a41c6), front/src/lib/courriels-affaires.ts#VERDICTS_RELEVE, front/src/lib/journal-verdicts.ts#TEINTE_DU_TON (tables-clients.json).

/// Ce que le site écrit des Courriels affaires de l'Espace CS et que le contrat ne sert pas.
enum TablesCourriels {
    /// Ce que la relève a fait d'un message (`VERDICTS_RELEVE`), teinté par son ton.
    static var verdicts: [String: LibelleTeinte] {
        [
            "accepte": LibelleTeinte(Langue.texte("Ajouté au fil"), "badge-green"),
            "relance": LibelleTeinte(Langue.texte("Transmis au conseil"), "badge-blue"),
            "refuse": LibelleTeinte(Langue.texte("Refusé"), "badge-orange"),
            "ignore": LibelleTeinte(Langue.texte("Ignoré"), "badge-gray"),
            "a_classer": LibelleTeinte(Langue.texte("À classer"), "badge-orange"),
        ]
    }
}
