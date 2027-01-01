// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.82.4 (commit 272592d2724c1f37bb50fbfcb8b7cffdd488d48a), pièce jointe openapi.json de la release (CommentaireBail, RetourLot, RetraitLot, commentaire.maxLength).

/// Ce que le contrat borne d'un commentaire de bail (#820).
enum LimitesDuCommentaire {
    /// Les caractères qu'accepte un commentaire ; au-delà, le serveur répond 422.
    static let caracteres = 500
}
