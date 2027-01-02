// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une rangée de titres qui défile, le choisi souligné comme sur le site, le trait qui glisse de l'un à l'autre : les
/// rubriques de la Communauté (« Petites annonces » ne tient pas dans un segment) et celles d'une page à onglets
/// (#905). Du texte souligné, et non des pastilles : les onglets en sont partout dans l'app, et deux rangées pareilles
/// ne diraient pas laquelle commande l'autre.
struct BarreSoulignee<Element: Hashable & Identifiable>: View {
    let elements: [Element]
    @Binding var choisi: Element
    /// Jusqu'où la rangée va au-delà de sa place, dans une page qui a déjà ses marges ; 0 : elle tient d'un bord à
    /// l'autre de l'écran.
    var debord: CGFloat = 0
    /// Plus large que toute page : ce qui en dépasse est coupé par son défilement.
    private static var auDelaDeLaPage: CGFloat { 4000 }
    let libelle: (Element) -> String
    /// Pour les tests : `<identifiant>s` nomme la rangée, `<identifiant>.<repère>` chaque titre.
    let identifiant: String
    let repere: (Element) -> String
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @Namespace private var trait

    var body: some View {
        RangeeDePastilles(retenue: choisi, debord: debord, ancre: .center) {
            HStack(spacing: 22) {
                ForEach(elements) { element in
                    let retenu = element == choisi
                    Button {
                        withAnimation(mouvementReduit ? .none : .snappy) { choisi = element }
                    } label: {
                        Text(libelle(element))
                            .font(.subheadline.weight(retenu ? .semibold : .regular))
                            .foregroundStyle(retenu ? palette.text : palette.textMuted)
                            .padding(.vertical, 10)
                            .frame(minHeight: Mise.cible)
                            .overlay(alignment: .bottom) {
                                if retenu {
                                    Capsule()
                                        .fill(palette.primary)
                                        .frame(height: 3)
                                        .matchedGeometryEffect(id: "trait", in: trait)
                                }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    // Une barre de navigation ne grandit pas sans fin : au-delà, la loupe
                    // d'accessibilité montre le libellé en grand (appui long).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityShowsLargeContentViewer()
                    .accessibilityAddTraits(retenu ? [.isSelected, .isHeader] : [])
                    .accessibilityIdentifier("\(identifiant).\(repere(element))")
                    .repereDePastille(element)
                }
            }
            .padding(.horizontal, Mise.marge - debord)
        }
        // Le filet d'une rangée qui déborde court jusqu'aux bords de la PAGE, dont le défilement le coupe : arrêté
        // au débord, il dépassait de 20 pt la colonne de lecture d'un écran large (le Duo ouvert).
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.border).frame(height: 1)
                .padding(.horizontal, debord > 0 ? -Self.auDelaDeLaPage : 0)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Rubriques")
        .accessibilityIdentifier("\(identifiant)s")
    }
}
