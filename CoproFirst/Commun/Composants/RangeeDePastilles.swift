// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une rangée de pastilles qui défile (#888, comme l'Android) : un fondu au bord où il en reste, et la retenue
/// ramenée à l'écran quand elle change et au retour sur la page — visible, rien ne bouge (sauf au très grand
/// texte : elle se range alors par son début, même visible). Chaque pastille porte
/// son `repereDePastille(…)`, du même type que `retenue` : la retenue est ramenée hors du fondu.
struct RangeeDePastilles<Retenue: Hashable, Contenu: View>: View {
    let retenue: Retenue
    /// Jusqu'où la rangée va au-delà de sa place, de chaque côté (`jusquAuxBords`) : 0, elle s'arrête à sa place.
    var debord: CGFloat = 0
    /// Où ramener la retenue quand elle change ; `nil` : le moins possible.
    var ancre: UnitPoint?
    /// Où la ramener à l'ouverture et quand la largeur change ; `nil` : visible, rien ne bouge. Une rangée qui
    /// commence par des menus ne les pousse pas hors de l'écran.
    var ancreDeLargeur: UnitPoint?
    /// Quand la liste des pastilles change sans la retenue (des onglets qui arrivent), elle se replace aussi.
    var version: AnyHashable = 0
    @ViewBuilder let contenu: Contenu
    @Environment(\.dynamicTypeSize) private var taille
    @State private var place: CGFloat?

    /// « Le moins possible » montrait la FIN d'une pastille plus large que la rangée : au très grand texte, la retenue
    /// s'y range par son début (#888).
    private var parSonDebut: UnitPoint? { taille.isAccessibilitySize ? .leading : nil }

    /// Ce que le repère d'une pastille déborde d'elle : la part du fondu qui mord sur la place où elle s'arrête.
    /// Rien avant iOS 18, sans fondu.
    private var retrait: CGFloat {
        guard #available(iOS 18.0, *) else { return 0 }
        return max(0, largeurDuFondu - debord)
    }

    var body: some View {
        ScrollViewReader { lecteur in
            ScrollView(.horizontal) {
                contenu
                    .environment(\.retraitDeRappel, retrait)
                    .environment(
                        \.largeurDePastille, place.map { PlafondDePastille.largeur(place: $0, retrait: retrait) })
            }
                .scrollIndicators(.hidden)
                .scrollClipDisabled(debord > 0)
                .jusquAuxBords(debord)
                // La largeur change à l'ouverture de la page et de la colonne de fiche de l'iPad (#746).
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largeur in
                    place = largeur
                    lecteur.scrollTo(RepereDeRappel(retenue), anchor: ancreDeLargeur ?? parSonDebut)
                }
                // Sans animation posée ici : elle arrêtait la rangée 13 points trop loin (mesuré sur la barre
                // d'onglets). La rangée se place d'un coup (constaté à l'image, #888).
                .onChange(of: [AnyHashable(retenue), version]) {
                    lecteur.scrollTo(RepereDeRappel(retenue), anchor: ancre ?? parSonDebut)
                }
        }
    }
}

/// La largeur du fondu d'un bord.
private let largeurDuFondu: CGFloat = 28

extension EnvironmentValues {
    @Entry fileprivate var retraitDeRappel: CGFloat = 0
    /// La plus grande largeur d'une pastille dans sa rangée (#912) ; `nil` hors d'une rangée, ou pas encore mesurée.
    @Entry var largeurDePastille: CGFloat?
}

/// Une pastille plus large que sa rangée ne se lisait jamais en entier (#912) : elle y prend au plus la place qui se
/// voit hors du fondu, et passe à la ligne — comme une capsule de `RangeesQuiPassent` (#191).
struct PlafondDePastille: Layout {
    let largeur: CGFloat?

    static func largeur(place: CGFloat, retrait: CGFloat) -> CGFloat { max(Mise.cible, place - 2 * retrait) }

    static func taille(_ mesure: (ProposedViewSize) -> CGSize, largeur: CGFloat?) -> CGSize {
        let ideale = mesure(.unspecified)
        guard let largeur, ideale.width > largeur else { return ideale }
        let pliee = mesure(ProposedViewSize(width: largeur, height: nil))
        return CGSize(width: min(pliee.width, largeur), height: pliee.height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first.map { vue in Self.taille({ vue.sizeThatFits($0) }, largeur: largeur) } ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Un type à lui : `scrollTo` d'une valeur nue prenait la pastille, que son `ForEach` identifie déjà ainsi.
private struct RepereDeRappel: Hashable {
    let valeur: AnyHashable

    init(_ valeur: some Hashable) { self.valeur = AnyHashable(valeur) }
}

/// Plus large que sa pastille de `retraitDeRappel` de chaque côté, invisible, sans place ni toucher : c'est lui que la
/// rangée ramène à l'écran.
private struct RepereDePastille<Repere: Hashable>: ViewModifier {
    let repere: Repere
    @Environment(\.retraitDeRappel) private var retrait
    @Environment(\.largeurDePastille) private var largeur

    func body(content: Content) -> some View {
        PlafondDePastille(largeur: largeur) { content }.background {
            // `.id` sous le rembourrage négatif : posé dessus, il rendait le cadre de la pastille.
            Color.clear.id(RepereDeRappel(repere)).padding(.horizontal, -retrait).allowsHitTesting(false)
        }
    }
}

extension View {
    /// Le repère d'une pastille dans une `RangeeDePastilles`, à la place de `.id(…)` : ramenée à l'écran, elle se lit
    /// en entier, hors du fondu (#888). Se pose EN DERNIER, après l'accessibilité : posé avant, il entre dans
    /// l'élément, dont le cadre (celui que VoiceOver entoure) gagne le retrait de chaque côté.
    func repereDePastille(_ repere: some Hashable) -> some View { modifier(RepereDePastille(repere: repere)) }

    /// Une rangée qui va jusqu'à `debord` au-delà de sa place, de chaque côté, la même marge en retrait de son
    /// contenu : au repos rien ne bouge, et tout ce qui se voit répond au doigt — un toucher hors du cadre d'un
    /// `ScrollView` est perdu, même sur ce qu'il dessine sans le couper (#888). Avec le fondu des bords.
    /// `safeAreaPadding`, pas `contentMargins` : avec ce dernier, Espace CS › Baux ouvert par une alerte laissait sa
    /// pastille à x = 1074 sur un écran de 402 (193 avec celui-ci) ; la cause est inconnue.
    func jusquAuxBords(_ debord: CGFloat) -> some View {
        safeAreaPadding(.horizontal, debord)
            .fonduAuxBords()
            .padding(.horizontal, -debord)
    }

    /// Le fondu des bords d'une rangée qui défile : au bord où il reste quelque chose, rien quand tout tient ni au
    /// bout (#888). iOS 18 ; avant, la rangée reste nette.
    @ViewBuilder
    func fonduAuxBords() -> some View {
        if #available(iOS 18.0, *) {
            modifier(FonduAuxBords())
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

    /// `decalage` : l'abscisse du contenu au bord gauche du cadre (négative au repos, d'une marge en retrait) ;
    /// `largeur` : celle du cadre.
    init(decalage: CGFloat, largeur: CGFloat, contenu: CGFloat) {
        avant = decalage > 1
        apres = contenu - decalage - largeur > 1
    }
}

@available(iOS 18.0, *)
private struct FonduAuxBords: ViewModifier {
    @State private var restes = RestesDeRangee()

    func body(content: Content) -> some View {
        content
            .mask {
                HStack(spacing: 0) {
                    bord(restes.avant, de: .leading, vers: .trailing)
                    Rectangle()
                    bord(restes.apres, de: .trailing, vers: .leading)
                }
                // Le masque ne coupe que les côtés.
                .padding(.vertical, -Mise.marge)
                .animation(.easeOut(duration: 0.15), value: restes)
            }
            .onScrollGeometryChange(for: RestesDeRangee.self) { geometrie in
                RestesDeRangee(
                    decalage: geometrie.contentOffset.x, largeur: geometrie.containerSize.width,
                    contenu: geometrie.contentSize.width)
            } action: { _, nouveaux in
                restes = nouveaux
            }
    }

    /// Un masque : seule l'opacité compte.
    private func bord(_ reste: Bool, de: UnitPoint, vers: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(reste ? 0 : 1), .black], startPoint: de, endPoint: vers)
            .frame(width: largeurDuFondu)
    }
}
