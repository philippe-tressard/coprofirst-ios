// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'onglet ouvert d'une page, gardé hors de son écran (#865).
///
/// Changer de mise — plier un iPhone, tourner un iPad — reconstruit la page : un onglet tenu dans un
/// `@State` revenait au premier, et la fiche ouverte sous lui se perdait. Celui-ci se retrouve dans la
/// `MemoireDesSelections` de la résidence, à côté de l'élément ouvert des listes, et **dès le premier
/// rendu** : aucun autre onglet ne se charge pour rien, aucun `onChange` ne prend la reprise pour un geste.
///
/// `@OngletTenu(page: "mon-lot", defaut: "lots") private var ouvert`, puis `ouvert.onglet`,
/// `ouvert.sous`, et `$ouvert.choisi` pour la barre. Un onglet que le compte n'a plus : la page en juge.
@MainActor @propertyWrapper
struct OngletTenu: DynamicProperty {
    @State private var choisi: OngletVise?
    @Environment(\.selectionsDeLaPage) private var selections
    private let defaut: OngletVise

    /// `defaut` vide : la page prend le premier de sa barre (`CadreAOnglets`).
    init(page: String, defaut: String = "") { self.defaut = OngletVise(page: page, onglet: defaut) }

    var wrappedValue: OngletVise {
        get { choisi ?? selections?.onglet ?? defaut }
        nonmutating set {
            choisi = newValue
            selections?.noter(onglet: newValue)
        }
    }

    var projectedValue: Binding<OngletVise> {
        Binding { wrappedValue } set: { wrappedValue = $0 }
    }
}

@MainActor extension SelectionsDeLaPage {
    /// L'onglet noté de la page : en mémoire seulement, jamais dans le marque-page sur disque.
    var onglet: OngletVise? { memoire.reprendre(OngletVise.self, sous: cle("onglet")) }

    func noter(onglet: OngletVise) { memoire.noter(onglet, sous: cle("onglet")) }
}
