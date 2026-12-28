// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.44.0 (commit 94624c6741391b661a945b75d62660a85d4fce84), openapi.json de la release (info.version).

/// Le contrat du PLANCHER : celui sur lequel l'app se génère (`scripts/generateurs/_plancher.py`).
extension VersionContrat {
    /// Une installation qui sert un contrat plus ancien ne se décode plus : la découverte
    /// le dit (« cette résidence doit être mise à jour »), au lieu d'une erreur muette.
    static let plancher = VersionContrat(4, 19, 0)

    /// Au-dessus du plancher : l'annulation d'une sortie à venir — servi depuis v4.47.0 (contrat 4.23.0).
    static let annulerSortie = VersionContrat(4, 23, 0)

    /// Au-dessus du plancher : l'arrivée ou l'achat déclaré — servi depuis v4.52.0 (contrat 4.28.0).
    static let arriveeDeclaree = VersionContrat(4, 28, 0)

    /// Au-dessus du plancher : la connexion de l'app par le navigateur — servi depuis v4.45.0 (contrat 4.20.0).
    static let connexionApp = VersionContrat(4, 20, 0)

    /// Au-dessus du plancher : l'entrée « Départs » de l'Espace CS, qui ouvre le site — servi depuis v4.56.0 (contrat 4.30.0).
    static let departsDuConseil = VersionContrat(4, 30, 0)

    /// Au-dessus du plancher : les lots à confirmer, au seul nom de famille — servi depuis v4.61.0 (contrat 4.33.0).
    static let lotsDuNom = VersionContrat(4, 33, 0)

    /// Au-dessus du plancher : la question de la mesure fermée sans réponse — servi depuis v4.63.0 (contrat 4.37.0).
    static let questionMesure = VersionContrat(4, 37, 0)
}
