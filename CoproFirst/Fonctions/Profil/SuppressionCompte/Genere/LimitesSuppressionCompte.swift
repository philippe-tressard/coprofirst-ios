// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), pièce jointe openapi.json de la release (DemandeSuppressionCreate, motif.maxLength).

/// Ce que le contrat borne de la suppression d'un compte (#875).
enum LimitesSuppressionCompte {
    /// Les caractères qu'accepte le commentaire ; au-delà, le serveur répond 422.
    static let commentaire = 1000
}
