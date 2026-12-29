// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une rangée de pastilles qui défile (#888, comme l'Android) : un fondu au bord où il en reste, et la retenue
/// ramenée à l'écran quand elle change et au retour sur la page — visible, rien ne bouge. Chaque pastille porte
/// son `.id(…)`, du même type que `retenue`.
struct RangeeDePastilles<Retenue: Hashable, Contenu: View>: View {
    let retenue: Retenue
    /// Ce que la rangée dessine au-delà de son cadre, de chaque côté : 0, elle se coupe à son bord.
    var debord: CGFloat = 0
    /// Où ramener la retenue quand elle change ; `nil` : le moins possible.
    var ancre: UnitPoint?
    /// Où la ramener à l'ouverture et quand la largeur change ; `nil` : visible, rien ne bouge. Une rangée qui
    /// commence par des menus ne les pousse pas hors de l'écran.
    var ancreDeLargeur: UnitPoint?
    /// Quand la liste des pastilles change sans la retenue (des onglets qui arrivent), elle se replace aussi.
    var version: AnyHashable = 0
    @ViewBuilder let contenu: Contenu
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    var body: some View {
        ScrollViewReader { lecteur in
            ScrollView(.horizontal) { contenu }
                .scrollIndicators(.hidden)
                .scrollClipDisabled(debord > 0)
                .fonduAuxBords(debord)
                // La largeur change à l'ouverture de la page et de la colonne de fiche de l'iPad (#746).
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in
                    lecteur.scrollTo(retenue, anchor: ancreDeLargeur)
                }
                .onChange(of: [AnyHashable(retenue), version]) {
                    withAnimation(mouvementReduit ? nil : .snappy) { lecteur.scrollTo(retenue, anchor: ancre) }
                }
        }
    }
}

extension View {
    /// Le fondu des bords d'une rangée qui défile : au bord où il reste quelque chose, rien quand tout tient ni au
    /// bout (#888). `debord` : ce qu'elle dessine au-delà de son cadre. iOS 18 ; avant, la rangée reste nette.
    @ViewBuilder
    func fonduAuxBords(_ debord: CGFloat = 0) -> some View {
        if #available(iOS 18.0, *) {
            modifier(FonduAuxBords(debord: debord))
        } else {
            self
        }
    }
}

/// De quel côté il reste des pastilles hors de l'écran.
struct RestesDeRangee: Equatable {
    var avant = false
    var apres = false

    init() {}

    /// `decalage` : de combien la rangée a défilé ; `largeur` : celle de son cadre ; `debord` : ce qu'elle montre
    /// au-delà, de chaque côté.
    init(decalage: CGFloat, largeur: CGFloat, contenu: CGFloat, debord: CGFloat) {
        avant = decalage - debord > 1
        apres = contenu - decalage - largeur - debord > 1
    }
}

@available(iOS 18.0, *)
private struct FonduAuxBords: ViewModifier {
    let debord: CGFloat
    @State private var restes = RestesDeRangee()

    func body(content: Content) -> some View {
        content
            .mask {
                HStack(spacing: 0) {
                    bord(restes.avant, de: .leading, vers: .trailing)
                    Rectangle()
                    bord(restes.apres, de: .trailing, vers: .leading)
                }
                .padding(.horizontal, -debord)
                // Le masque ne coupe que les côtés.
                .padding(.vertical, -Mise.marge)
                .animation(.easeOut(duration: 0.15), value: restes)
            }
            .onScrollGeometryChange(for: RestesDeRangee.self) { [debord] geometrie in
                RestesDeRangee(
                    decalage: geometrie.contentOffset.x + geometrie.contentInsets.leading,
                    largeur: geometrie.containerSize.width, contenu: geometrie.contentSize.width, debord: debord)
            } action: { _, nouveaux in
                restes = nouveaux
            }
    }

    /// Un masque : seule l'opacité compte.
    private func bord(_ reste: Bool, de: UnitPoint, vers: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(reste ? 0 : 1), .black], startPoint: de, endPoint: vers)
            .frame(width: 28)
    }
}
