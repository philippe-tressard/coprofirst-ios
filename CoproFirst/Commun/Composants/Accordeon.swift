// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

// L'ACCORDÉON d'une liste (`accordeon.ts` du site) : déplier un bloc replie les autres. Écrit une fois pour
// les baux, par personne puis par lot (#906), et pour les badges de la copropriété, par porteur (#929).

/// Le bloc choisi d'un accordéon : jamais touché (le seul de sa liste s'ouvre alors), replié à la main
/// (il ne se rouvre pas), ou celui qu'on a ouvert.
enum Depli<Choix: Hashable & Sendable>: Hashable, Sendable {
    case jamais, replie
    case ouvert(Choix)

    /// L'élément ouvert d'une liste (`ouvertOuSeul` du site) : un choix qui n'y est plus vaut « pas de choix ».
    func ouvertOuSeul<Element>(_ liste: [Element], est: (Element, Choix) -> Bool) -> Element? {
        switch self {
        case .replie: return nil
        case .ouvert(let choix):
            if let choisi = liste.first(where: { est($0, choix) }) { return choisi }
        case .jamais: break
        }
        return liste.count == 1 ? liste.first : nil
    }

    /// « Replié à la main » vaut pour la liste qu'on regardait (`rouvertParUneAutreListe` du site) : une autre
    /// recherche, un autre filtre, et le seul à répondre s'ouvre de nouveau.
    mutating func autreListe() {
        if self == .replie { self = .jamais }
    }
}

/// Un bloc pliable d'une liste : son état, ce qui se lit sous son titre, et où le défilement le ramène une
/// fois ouvert.
struct Pliage {
    let ouvert: Bool
    var precision: String?
    let identifiant: String
    let basculer: () -> Void

    /// Déplie ou replie ; ce qu'on ouvre (`ancre`, `nil` quand on replie) reste à l'écran, quand le repli du
    /// voisin l'en aurait sorti.
    @MainActor
    static func basculer(
        versLe ancre: String?, dans defilement: ScrollViewProxy?, anime: Bool, _ changer: () -> Void
    ) {
        let mouvement: Animation? = anime ? .snappy : nil
        withAnimation(mouvement, changer)
        guard let ancre else { return }
        Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            withAnimation(mouvement) { defilement?.scrollTo(ancre) }
        }
    }
}

/// L'en-tête d'un de ces blocs (`EnTeteDepliable`), son identifiant servant aussi d'ancre.
struct EnTetePliee<Etat: View>: View {
    let titre: String
    let police: Font
    let pli: Pliage
    @ViewBuilder let etat: () -> Etat

    var body: some View {
        EnTeteDepliable(
            titre: titre, precision: pli.precision, police: police, hauteurMinimale: Mise.cible,
            deplie: Binding { pli.ouvert } set: { _ in pli.basculer() }, deplier: TextesPliage.deplier,
            replier: TextesPliage.replier, etat: etat
        )
        .accessibilityIdentifier(pli.identifiant)
        .id(pli.identifiant)
    }
}

/// L'indication d'un en-tête d'accordéon.
enum TextesPliage {
    static var deplier: String { Langue.texte("Déplie la section") }
    static var replier: String { Langue.texte("Replie la section") }
}
