// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/bandeaux-installation.ts#BANDEAU_SUSPENDUE (tables-clients.json).
// swiftlint:disable line_length

/// Le bandeau d'une installation suspendue par la référence, en lecture seule (R6).
enum TexteBandeauSuspendue {
    /// `BANDEAU_SUSPENDUE.titre`
    static var titre: String { Langue.texte("Installation suspendue") }
    /// `BANDEAU_SUSPENDUE.precision`
    static var precision: String { Langue.texte("lecture seule") }
    /// `BANDEAU_SUSPENDUE.texte`
    static var texte: String { Langue.texte("Tout reste consultable, mais rien ne peut être ajouté ni modifié. L’administrateur de la copropriété peut en exporter les données ; l’opérateur de l’installation s’adresse à la référence pour la rétablir.") }
}
// swiftlint:enable line_length
