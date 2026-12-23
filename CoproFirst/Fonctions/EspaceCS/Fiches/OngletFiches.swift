// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Espace CS › Fiches** (`OngletFiches.svelte`, #746, coprofirst#3780) : la recherche à filtres, puis la
/// fiche complète d'une personne, avec ou sans compte, ou d'un lot — poussée sur iPhone, à côté de la liste sur
/// iPad (#222). En lecture : le PDF d'une fiche et le plan des lots restent au site.
///
/// Les routes sont au-dessus du plancher : une résidence qui ne les sert pas le dit, et renvoie à son site.
struct OngletFiches: OngletDePage {
    let contexte: ContexteOnglet
    @State private var choisie: FicheAOuvrir?

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if !contexte.installation.sert(.fiches) {
            FichesPlusTard(installation: contexte.installation)
        } else if let service = contexte.serviceFiches {
            let source = SourceDesFiches(service: service, installation: contexte.installation)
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

/// Ce qu'une fiche emporte pour en ouvrir une autre : une fiche poussée ne lit pas l'environnement de celle
/// d'où elle vient.
struct SourceDesFiches {
    let service: any ServiceFiches
    let installation: Installation
}

/// La résidence sert un contrat antérieur aux fiches lues ici (4.4.0) :
/// l'onglet le dit, et mène à l'Espace CS du site.
private struct FichesPlusTard: View {
    let installation: Installation
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NoteAcces(titre: TextesFiches.plusTardTitre, texte: TextesFiches.plusTard, pictogramme: "hourglass")
                .accessibilityIdentifier("fiches.plusTard")
            Link(destination: CheminDuSite.adresse(page: "espace-cs", sur: installation.adresse)) {
                Label(TextesFiches.espaceSurLeSite, systemImage: "arrow.up.forward.square")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: Mise.cible)
            }
            .tint(palette.primary)
        }
    }
}
