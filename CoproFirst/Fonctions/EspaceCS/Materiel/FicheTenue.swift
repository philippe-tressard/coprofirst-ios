// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// La fiche dépliée survit au changement de présentation (#926), comme l'onglet ouvert
    /// (`OngletTenu`, #865) : la charnière d'un iPhone pliable se lit après le premier écran, et le carnet
    /// reconstruisait l'onglet, la fiche de l'étiquette repliée. Son identifiant seul, en mémoire seule ;
    /// quitter l'onglet l'oublie — la liste se retrouve pliée, comme à l'arrivée.
    func ficheTenue(_ etat: EtatMateriel, par porte: PorteMateriel) -> some View {
        modifier(FicheTenue(etat: etat, porte: porte))
    }
}

private struct FicheTenue: ViewModifier {
    let etat: EtatMateriel
    let porte: PorteMateriel
    @State private var presentation: PresentationNavigation?
    @Environment(Parcours.self) private var parcours
    @Environment(\.selectionsDeLaPage) private var selections

    func body(content: Content) -> some View {
        content
            .onAppear {
                presentation = parcours.presentation
                // De retour d'une page poussée, l'onglet a gardé la sienne : elle se note à nouveau.
                if etat.tenue == nil, let fiche = selections?.ficheMateriel {
                    Task { await etat.viser(fiche, par: porte) }
                } else {
                    selections?.noter(ficheMateriel: etat.tenue)
                }
            }
            .onChange(of: etat.tenue) { _, fiche in selections?.noter(ficheMateriel: fiche) }
            .onDisappear {
                if presentation == parcours.presentation { selections?.noter(ficheMateriel: nil) }
            }
    }
}

@MainActor extension SelectionsDeLaPage {
    /// La fiche dépliée de « Matériel & clés » : jamais dans le marque-page sur disque.
    fileprivate var ficheMateriel: Int? { memoire.reprendre(Int.self, sous: cle("materiel")) }

    fileprivate func noter(ficheMateriel fiche: Int?) { memoire.noter(fiche, sous: cle("materiel")) }
}
