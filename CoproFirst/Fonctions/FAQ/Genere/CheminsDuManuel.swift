// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.153.2 (commit e711cf88818c9cac3f956ed8cf377ff682bf0f24), api/app/utils/manuel_pdf.py#CHEMINS_DU_MANUEL (constantes-clients.json).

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
