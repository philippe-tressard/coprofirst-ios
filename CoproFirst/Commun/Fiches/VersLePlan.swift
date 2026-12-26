// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension SourceDesFiches {
    /// Les fiches ouvertes d'une liste de l'Espace CS proposent le plan des lots : `choisie` se referme, PUIS la
    /// page passe à l'onglet du plan. C'est le geste qui le fait : une liste couverte par sa fiche n'observe rien,
    /// et l'onglet quitté le premier laissait sa fiche poussée.
    @MainActor
    func menantAuPlan(_ choisie: Binding<FicheAOuvrir?>, par parcours: Parcours) -> SourceDesFiches {
        var source = self
        source.versLePlan = { lot in
            choisie.wrappedValue = nil
            parcours.porte.lotDuPlan = lot
            Task { parcours.porte.ongletVise = OngletVise(page: "espace-cs", onglet: "plan-lots") }
        }
        return source
    }
}
