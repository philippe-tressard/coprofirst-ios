// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.92.3 (commit b015e9afe89930935eb337998d8e8b81462a41c6), pièce jointe openapi.json de la release (AccesAdminBody).

/// Ce que le contrat borne de la saisie d'un accès du parc, et que le client généré n'expose pas (#943).
enum LimitesAcces {
    /// La référence gravée sur l'objet (`maxLength` de `AccesAdminBody.code`).
    static let codeMax = 500
    /// Le commentaire du conseil (`maxLength` de `AccesAdminBody.commentaire`).
    static let commentaireMax = 1000
    /// La note pour l'occupant (`maxLength` de `AccesAdminBody.note_occupant`).
    static let noteMax = 1000
    /// Le numéro du dossier lié (`maxLength` de `AccesAdminBody.ticket_numero`).
    static let dossierMax = 500
}
