// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// « Où se trouve mon lot » (coprofirst#3990, #747) : les étages des lots du compte de la SESSION, voisins
/// muets — le masquage se fait au serveur.
protocol ServicePlan: Sendable {
    /// GET /plan/mes-niveaux : aucun paramètre.
    func mesNiveaux(_ installation: Installation) async throws -> [EtagePlan]
}
