// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.155.0 (commit a992cfff0e7d8958ee2f6d24c69becafb9ccc671), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(3, 11, 0)

    /// Au-dessus du plancher : le constat des télécommandes (coprofirst#3698, #3702) — servi depuis v3.157.0 (contrat 3.14.0).
    static let constatsTelecommandes = VersionContrat(3, 14, 0)
}
