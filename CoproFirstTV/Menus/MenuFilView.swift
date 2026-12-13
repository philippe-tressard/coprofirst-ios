// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import SwiftUI

/// Le Fil entier, rangé pour son menu (#582) — sans vue, donc testé seul : les rubriques qu'il
/// porte (le filtre), puis ses éléments jour par jour, au jour de Paris (`Chronologie.calendrier`,
/// celui que le serveur sert, #522). Dans un jour, l'ordre servi : rien n'est recomposé.
struct FilDuMenu: Equatable, Sendable {
    struct Jour: Equatable, Sendable {
        let jour: Date
        let elements: [ElementDuHall]
    }

    /// Les libellés des rubriques présentes, dans l'ordre où le Fil les sert la première fois.
    let rubriques: [String]
    /// La rubrique retenue, si le Fil la porte encore : relu sans elle, il revient à « Tout »
    /// plutôt qu'à une page vide sans pastille cochée.
    let rubrique: String?
    let jours: [Jour]

    /// `rubrique` : le libellé retenu (`NatureDuFil.libelle`) ; `nil`, tout le Fil.
    init(_ elements: [ElementDuHall], rubrique demandee: String?) {
        var vues = Set<String>()
        let presentes = elements.map(\.nature.libelle).filter { vues.insert($0).inserted }
        let rubrique = demandee.flatMap { presentes.contains($0) ? $0 : nil }
        rubriques = presentes
        self.rubrique = rubrique
        let retenus = elements.filter { rubrique == nil || $0.nature.libelle == rubrique }
        let calendrier = Chronologie.calendrier
        var ordre: [Date] = []
        var parJour: [Date: [ElementDuHall]] = [:]
        for element in retenus {
            let jour = calendrier.startOfDay(for: element.date)
            if parJour[jour] == nil { ordre.append(jour) }
            parJour[jour, default: []].append(element)
        }
        jours = ordre.sorted(by: >).map { Jour(jour: $0, elements: parJour[$0] ?? []) }
    }
}

/// Le menu Fil (#582) : tout le Fil du compte — l'Accueil n'en montre que la tête —, filtré par
/// rubrique, jour par jour (« AUJOURD'HUI · LUNDI 2 », les en-têtes du Fil de l'iPhone). Chaque
/// carte est celle du carrousel, une urgence celle de l'Accueil ; un clic l'ouvre en plein écran.
struct MenuFilView: View {
    let diffusion: DiffusionDuFil
    let navigation: NavigationTV
    @State private var rubrique: String?
    @FocusState private var focus: String?
    @Environment(\.palette) private var palette

    var body: some View {
        let menu = FilDuMenu(diffusion.fil.elements, rubrique: rubrique)
        PageDuHall(residence: diffusion.residence.nom, identifiant: "hall.menu.fil") {
            if diffusion.fil.elements.isEmpty {
                ContentUnavailableView(EcranDeHall.filVideMenu, systemImage: "newspaper")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                filtre(menu.rubriques, retenue: menu.rubrique)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: MiseTV.joint) {
                        ForEach(menu.jours, id: \.jour) { jour in
                            Text(Chronologie.entete(jour.jour))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.textMuted)
                                .padding(.top, 8)
                            LazyVGrid(columns: colonnes, alignment: .leading, spacing: MiseTV.joint) {
                                ForEach(jour.elements) { element in
                                    carte(element)
                                }
                            }
                        }
                    }
                    // La place du soulèvement de la carte qui a le focus.
                    .padding(.vertical, MiseTV.joint)
                }
                .scrollClipDisabled()
            }
        }
        .focusEstUnGeste(focus, navigation)
    }

    /// « Tout », puis une pastille par rubrique présente, sur une ligne qui défile au focus ; la
    /// retenue porte la coche et la teinte de la résidence.
    private func filtre(_ rubriques: [String], retenue: String?) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 16) {
                pastille(EcranDeHall.tout, retenue: retenue == nil) { rubrique = nil }
                ForEach(rubriques, id: \.self) { libelle in
                    pastille(libelle, retenue: retenue == libelle) { rubrique = libelle }
                }
            }
            // La place du soulèvement de la pastille qui a le focus.
            .padding(.vertical, 12)
        }
        .scrollClipDisabled()
        .focusSection()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.menu.fil.rubriques")
    }

    private func pastille(_ libelle: String, retenue: Bool, choisir: @escaping () -> Void) -> some View {
        Button(action: choisir) {
            HStack(spacing: 8) {
                if retenue { Image(systemName: "checkmark").accessibilityHidden(true) }
                Text(libelle)
            }
            .font(.callout.weight(retenue ? .bold : .semibold))
            .foregroundStyle(retenue ? palette.primary : palette.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .focused($focus, equals: "rubrique.\(libelle)")
        .accessibilityAddTraits(retenue ? .isSelected : [])
        .accessibilityIdentifier("hall.menu.fil.rubrique.\(libelle)")
    }

    private func carte(_ element: ElementDuHall) -> some View {
        let tuile: TuileDuHall = element.registre == .urgent ? .urgence(element) : .carte(element)
        return BoutonDeTuile(tuile: tuile, diffusion: diffusion, focus: $focus, prefixe: "hall.menu.fil") {
            navigation.ouvrir(tuile)
        }
        .frame(height: MiseTV.carrousel)
    }

    /// Les quatre colonnes du carrousel de l'Accueil : une carte y a la même taille.
    private var colonnes: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: MiseTV.joint), count: MiseTV.placesCarrousel)
    }
}
