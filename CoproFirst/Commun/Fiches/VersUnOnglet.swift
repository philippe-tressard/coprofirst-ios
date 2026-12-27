// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension SourceDesFiches {
    /// Les fiches ouvertes d'une liste de l'Espace CS mènent à deux autres onglets : le plan des lots, et le bail
    /// d'un arrivant à préparer (#837). `choisie` se referme, PUIS la page passe à l'onglet. C'est
    /// le geste qui le fait : une liste couverte par sa fiche n'observe rien, et l'onglet quitté le premier laissait sa fiche poussée.
    @MainActor
    func menantAuxOnglets(_ choisie: Binding<FicheAOuvrir?>, par parcours: Parcours) -> SourceDesFiches {
        func ouvrir(_ onglet: String) {
            choisie.wrappedValue = nil
            Task { parcours.porte.ongletVise = OngletVise(page: "espace-cs", onglet: onglet) }
        }
        var source = self
        source.versLePlan = { lot in
            parcours.porte.lotDuPlan = lot
            ouvrir("plan-lots")
        }
        source.versLeBail = { bail in
            parcours.porte.bailAPreparer = bail
            ouvrir("baux")
        }
        return source
    }
}
