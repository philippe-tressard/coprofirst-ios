// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Espace CS › Fiches** (`OngletFiches.svelte`, #746, coprofirst#3780) : la recherche à filtres, puis la
/// fiche complète d'une personne, avec ou sans compte, ou d'un lot — poussée sur iPhone, à côté de la liste sur
/// iPad (#222). En lecture : le PDF d'une fiche et le plan des lots restent au site.
struct OngletFiches: OngletDePage {
    let contexte: ContexteOnglet
    @State private var choisie: FicheAOuvrir?
    @Environment(Parcours.self) private var parcours

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if let service = contexte.serviceFiches {
            let source = SourceDesFiches(service: service, installation: contexte.installation)
                .menantAuxOnglets($choisie, par: parcours)
            ListeEtFiche(selection: $choisie, memoire: "fiches") {
                RechercheFiches(source: source, actualisation: contexte.actualisation)
            } fiche: { cible in
                SuiteDeFiches(depart: cible, source: source)
            }
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }
}
