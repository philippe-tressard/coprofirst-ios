// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Un porteur et ce qu'il détient (`GroupeParc` de `parc-acces.ts`, #929). Le nom AFFICHÉ fait le groupe :
/// deux conjoints sur un lot et l'un d'eux seul sur un autre sont deux porteurs — et deux homonymes partagent
/// une ligne, limite connue et acceptée, comme au site.
struct GroupeDuParc: Hashable, Sendable, Identifiable {
    /// Le nom servi (`porteur_nom`) : « Prénom NOM », « En stock », ou « — ».
    let nom: String
    /// Ses badges Vigik, puis ses télécommandes.
    let acces: [AccesDuParc]

    var id: String { nom }
    /// Un nom que personne ne connaît se DIT : un tiret seul se lirait comme un oubli de l'écran.
    var titre: String { nom == FormatsDuSite.tiret ? TextesBadgesCS.porteurNonRenseigne : nom }

    /// Le parc rangé sous ses porteurs, au rang servi, les accès sans personne à la fin.
    static func par(_ parc: [AccesDuParc]) -> [GroupeDuParc] {
        GroupesDeBaux.par(parc.sorted(by: AccesDuParc.parPorteur), cle: \.porteurNom).map { groupe in
            GroupeDuParc(
                nom: groupe.cle, acces: TypeAcces.allCases.flatMap { type in groupe.baux.filter { $0.type == type } })
        }
    }
}

/// Ce que l'onglet garde de sa liste : la recherche, le type et le porteur ouvert, un seul à la fois.
struct PliDuParc: Hashable, Sendable {
    var recherche = "" {
        didSet { if recherche != oldValue { porteur.autreListe() } }
    }
    var type: TypeAcces? {
        didSet { if type != oldValue { porteur.autreListe() } }
    }
    private var porteur = Depli<String>.jamais

    /// Les accès qui répondent, sous leurs porteurs : le compte d'un porteur est celui de ce qui s'affiche.
    func groupes(_ parc: [AccesDuParc]) -> [GroupeDuParc] {
        GroupeDuParc.par(
            parc.filter { acces in
                (type == nil || acces.type == type)
                    && Recherche.contientTousLesMots([acces.code, acces.porteurNom, acces.lotLibelle], recherche)
            })
    }

    func ouvert(_ groupes: [GroupeDuParc]) -> String? {
        porteur.ouvertOuSeul(groupes) { $0.nom == $1 }?.nom
    }

    mutating func basculer(_ groupe: GroupeDuParc, parmi groupes: [GroupeDuParc]) {
        porteur = ouvert(groupes) == groupe.nom ? .replie : .ouvert(groupe.nom)
    }
}
