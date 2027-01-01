// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.82.4 (commit 272592d2724c1f37bb50fbfcb8b7cffdd488d48a), pièce jointe openapi.json de la release v4.82.4 (ArriveeSaisie, ArriveeCompletee, BienSaisi).

/// Ce que le contrat borne d'une arrivée ou d'un achat déclaré (#837) ; au-delà, 422.
enum LimitesArrivee {
    /// Les caractères du nom de l'ancien copropriétaire.
    static let ancien = 120
    /// Les caractères du nom pour l'interphone.
    static let interphone = 120
    /// Les caractères du nom de la société.
    static let societe = 500
    /// Les biens d'une même déclaration.
    static let biens = 10
    /// Les caractères du numéro d'un bien.
    static let numero = 20
}
