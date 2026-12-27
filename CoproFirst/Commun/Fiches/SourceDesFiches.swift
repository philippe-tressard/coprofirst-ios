// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Ce qu'une fiche emporte pour en ouvrir une autre : une fiche poussée ne lit pas l'environnement de celle
/// d'où elle vient.
struct SourceDesFiches {
    let service: any ServiceFiches
    let installation: Installation
    /// Montre un lot sur le plan des lots ; absent là où aucun plan ne s'ouvre (« Ma fiche »).
    var versLePlan: (@MainActor (Int) -> Void)?
    /// Ouvre le bail d'un arrivant à préparer (#837) ; absent là où aucun bail ne s'enregistre.
    var versLeBail: (@MainActor (BailAPreparer) -> Void)?
}
