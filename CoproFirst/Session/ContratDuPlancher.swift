// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.60.1 (commit 33959027c64924ad496687ab7982a438f23afe7b), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(4, 32, 0)

    /// Au-dessus du plancher : la date de fin d'un dossier clos depuis « À confirmer » — servi depuis v4.69.0 (contrat 4.41.0).
    static let aConfirmer = VersionContrat(4, 41, 0)

    /// Au-dessus du plancher : les lots à confirmer, au seul nom de famille — servi depuis v4.61.0 (contrat 4.33.0).
    static let lotsDuNom = VersionContrat(4, 33, 0)

    /// Au-dessus du plancher : la revue des moyens d'entrer — servi depuis v4.62.0 (contrat 4.34.0).
    static let moyensDEntree = VersionContrat(4, 34, 0)

    /// Au-dessus du plancher : la question de la mesure fermée sans réponse — servi depuis v4.63.0 (contrat 4.37.0).
    static let questionMesure = VersionContrat(4, 37, 0)

    /// Au-dessus du plancher : « Plus tard » sur la question de la mesure — servi depuis v4.65.0 (contrat 4.38.0).
    static let questionPlusTard = VersionContrat(4, 38, 0)

    /// Au-dessus du plancher : le stand-by d'un dossier — servi depuis v4.68.0 (contrat 4.40.0).
    static let standBy = VersionContrat(4, 40, 0)

    /// Au-dessus du plancher : l'effacement immédiat du compte — servi depuis v4.67.0 (contrat 4.39.0).
    static let suppressionImmediate = VersionContrat(4, 39, 0)
}
