// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un bandeau de la liste (coprofirst#4415, #927) : un par type présent, les Archives à la fin. Tous pliés à
/// l'arrivée, un seul ouvert à la fois, les Archives comprises.
enum BandeauObjets: Hashable, Sendable {
    case type(NatureObjet)
    /// Ce qu'un serveur plus récent range sous un type que l'app ne connaît pas : rien ne disparaît.
    case autre
    case archives

    /// L'identifiant de l'en-tête, qui lui sert aussi d'ancre.
    var identifiant: String {
        switch self {
        case .type(let nature): "materiel.bandeau.\(nature.rawValue)"  // langue : interne
        case .autre: "materiel.bandeau.autre"
        case .archives: "materiel.archives"
        }
    }
}

extension ObjetCommun {
    /// Le bandeau où la fiche se range.
    var bandeau: BandeauObjets {
        archivee ? .archives : NatureObjet(rawValue: nature).map(BandeauObjets.type) ?? .autre
    }
}

/// Un bandeau et ses fiches, dans l'ordre servi.
struct SectionObjets: Identifiable, Equatable, Sendable {
    let id: BandeauObjets
    let objets: [ObjetCommun]

    /// `parNature` du site, dans l'ordre de ses types ; un bandeau vide ne se montre pas.
    static func liste(_ actifs: [ObjetCommun], archives: [ObjetCommun]) -> [SectionObjets] {
        let bandeaux = NatureObjet.allCases.map(BandeauObjets.type) + [.autre, .archives]
        let ranges = Dictionary(grouping: actifs + archives, by: \.bandeau)
        return bandeaux.compactMap { bandeau in ranges[bandeau].map { SectionObjets(id: bandeau, objets: $0) } }
    }

    /// Le bandeau ouvert : celui qu'on a choisi, sinon le seul type de la liste — des Archives ne comptent pas,
    /// et ne s'ouvrent que d'un toucher.
    static func ouverte(_ sections: [SectionObjets], _ pli: Depli<BandeauObjets>) -> BandeauObjets? {
        if pli == .ouvert(.archives), sections.contains(where: { $0.id == .archives }) { return .archives }
        return pli.ouvertOuSeul(sections.filter { $0.id != .archives }) { $0.id == $1 }?.id
    }
}

/// Un bandeau à l'écran : son titre, son compte, et ses cartes quand il est ouvert.
struct BandeauMateriel<Carte: View>: View {
    let section: SectionObjets
    let ouvert: Bool
    let basculer: () -> Void
    @ViewBuilder let carte: (ObjetCommun) -> Carte
    @Environment(\.palette) private var palette

    var body: some View {
        EnTetePliee(
            titre: TextesMateriel.bandeau(section.id), police: .headline,
            pli: Pliage(ouvert: ouvert, identifiant: section.id.identifiant, basculer: basculer)
        ) {
            Text(FormatsDuSite.nombre(section.objets.count))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(palette.textMuted)
        }
        .accessibilityAddTraits(.isHeader)
        if ouvert {
            LazyVStack(spacing: 10) {
                ForEach(section.objets) { objet in carte(objet).id(AncreObjet(id: objet.id)) }
            }
            .transition(.opacity)
        }
    }
}
