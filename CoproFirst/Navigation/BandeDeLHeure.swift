// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La bande de droite où l'iPhone pliable ouvert range l'heure et la batterie (#852) : vide
/// sous elles, elle reçoit les intercalaires du carnet, qui n'ouvrent plus une seconde
/// colonne à côté. Lue sur la zone sûre et sur ce qu'iOS dit masqué, jamais sur l'appareil ;
/// `nil` — pas de bande (portrait, iPad, iOS antérieur à 27.1), trop étroite, ou trop peu de
/// place sous l'heure —, le carnet garde sa tranche à gauche d'elle.
struct BandeDeLHeure: Equatable, Sendable {
    /// Ce qui sépare la page de la bande. Une page qui la TOUCHE y voit descendre ses boutons
    /// de barre (retour, cloche, « où suis-je »), sous l'heure, là où sont les intercalaires.
    /// Seuil mesuré le 27/12/2026 (iOS 27.2 : 0 pt les fait descendre, 0,34 suffit), qu'Apple ne
    /// documente pas : `CarnetDuPliableUITests`.
    static let filet: CGFloat = 1
    /// Ce que le coin arrondi du bas prend à un libellé : à 4 points du bord, « À propos » perdait
    /// son « s » ; à 10, il est entier (capture masquée, iOS 27.2, 27/12/2026).
    static let coin: CGFloat = 10

    let largeur: CGFloat
    /// Le bas de l'heure, depuis le haut de la zone sûre : les intercalaires commencent là.
    let sousLHeure: CGFloat
    /// De l'heure au coin arrondi du bas : la place des intercalaires, clavier ouvert ou non.
    let hauteur: CGFloat

    /// `marges` : la zone sûre ; la bande est sa marge de droite. Une zone masquée ailleurs (la
    /// caméra intérieure) ne compte pas ; une zone plus large que la bande est celle d'un autre sens de l'écran, en
    /// pleine rotation.
    init?(marges: EdgeInsets, ecran: EcranMasque) {
        let bord = ecran.taille.width - marges.trailing
        guard marges.trailing >= Mise.cible,
            let bas = ecran.zones.filter({ $0.minX >= bord - 1 }).map(\.maxY).max(),
            bas <= ecran.taille.height / 2
        else { return nil }
        largeur = marges.trailing
        sousLHeure = max(0, bas - marges.top)
        hauteur = ecran.taille.height - bas - Self.coin
    }
}

/// L'écran entier, et ce qu'iOS y dit couvert par autre chose que l'app : l'heure, une caméra.
struct EcranMasque: Equatable, Sendable {
    var taille = CGSize.zero
    var zones: [CGRect] = []
}

extension View {
    /// Tient `ecran` à jour des zones masquées de l'écran entier, marges sûres comprises :
    /// iOS ne rend que celles qui recouvrent la vue qui les demande.
    func lectureDesZonesMasquees(_ ecran: Binding<EcranMasque>) -> some View {
        background {
            GeometryReader { cadre in
                Color.clear.onChange(of: EcranMasque(taille: cadre.size, zones: cadre.zonesMasquees), initial: true) {
                    ecran.wrappedValue = $1
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }
}

extension GeometryProxy {
    // Comme `UIHinge` (`Posture`) : absent du SDK de la CI (Xcode 26), au poste seulement.
    fileprivate var zonesMasquees: [CGRect] {
        #if compiler(>=6.4)
        if #available(iOS 27.1, *) { return reservedRegions(kind: .occlusion).map(\.frame) }
        #endif
        return []
    }
}
