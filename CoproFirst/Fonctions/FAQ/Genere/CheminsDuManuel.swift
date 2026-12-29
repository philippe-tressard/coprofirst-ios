// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), api/app/utils/manuel_pdf.py#CHEMINS_DU_MANUEL (constantes-clients.json).

/// Le manuel utilisateur, un document par langue, aux mêmes ancres (coprofirst#3339).
enum CheminsDuManuel {
    /// Le chemin du manuel de `langue`, relatif à l'adresse de l'installation.
    static func chemin(_ langue: Langue) -> String {
        switch langue {
        case .fr: "manuel-utilisateur.html"
        case .en: "manuel-utilisateur.en.html"
        }
    }
}
