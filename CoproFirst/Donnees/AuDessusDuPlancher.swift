// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Des champs qu'une route TYPÉE sert et que le type généré ne porte pas : au-dessus du
/// plancher (#89), ou lus un à un (`LUS_UN_A_UN` de `scripts/generateurs/contrat.py`, #727).
/// L'API simulée les sert à la forme du serveur ; l'écran les relit dans le corps servi
/// (`Relecture.auDessusDuPlancher`), où un champ illisible n'éteint que lui-même.
///
/// `scripts/verifier-fixtures.py` les tolère dans ce schéma seulement, et échoue le jour
/// où le contrat du client les déclare. `contrat` dit la version qui les sert.
struct AuDessusDuPlancher: Sendable {
    let schema: String
    let champs: [String]
    let contrat: String
}
