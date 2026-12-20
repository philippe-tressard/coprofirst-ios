// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.158.1 (commit 925440f85fe1ccfb70c65ce4d4ae7b6ffbacff13), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(3, 15, 0)

    /// Au-dessus du plancher : la proposition de reclassement d'un dossier Bug — servi depuis v4.6.0 (contrat 3.17.0).
    static let reclassement = VersionContrat(3, 17, 0)
}
