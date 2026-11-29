// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.126.10 (commit 803696b615c922d3c0b93f69e2c81c6fa44c3e4c), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(2, 14, 0)

    /// Au-dessus du plancher : « Ajouter à mon agenda » (coprofirst#3164, #435) — servi depuis v3.128.0 (contrat 2.15.0).
    static let agenda = VersionContrat(2, 15, 0)

    /// Au-dessus du plancher : la mesure d'audience par jeton d'appareil (coprofirst#3195, #456) — servi depuis v3.132.0 (contrat 2.19.0).
    static let mesureParJeton = VersionContrat(2, 19, 0)

    /// Au-dessus du plancher : la TV du compte, appairée depuis le profil (coprofirst#3182, #443) — servi depuis v3.131.0 (contrat 2.18.0).
    static let televisions = VersionContrat(2, 18, 0)
}
