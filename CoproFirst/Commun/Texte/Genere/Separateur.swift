// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.130.1 (commit 163b0ec70dce07309bdac6a5e87e67386322d343), front/src/lib/separateurs.ts#SEPARATEUR (tables-clients.json).

/// Les séparateurs du site : une espace sécable avant, insécable après — la ligne se coupe devant eux, jamais après.
enum Separateur {
    /// `SEPARATEUR.point`
    static let point = " ·\u{00A0}"
    /// `SEPARATEUR.tiret`
    static let tiret = " —\u{00A0}"
    /// `SEPARATEUR.fleche`
    static let fleche = " →\u{00A0}"
}
