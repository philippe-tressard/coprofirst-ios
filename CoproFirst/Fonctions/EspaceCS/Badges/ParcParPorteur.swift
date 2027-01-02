// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Un porteur et ce qu'il détient (`GroupeParc` de `parc-acces.ts`, #929). La clé SERVIE
/// (`porteur_cle`, coprofirst#4424) fait le groupe (#937) : deux conjoints sur un lot et l'un d'eux seul sur un
/// autre sont deux porteurs, deux homonymes aussi.
struct GroupeDuParc: Hashable, Sendable, Identifiable {
    /// Ce qui réunit ses accès : interne, jamais affichée.
    let cle: String
    /// Le nom servi (`porteur_nom`) : « Prénom NOM », « En stock », ou « — ».
    let nom: String
    /// Ses badges Vigik, puis ses télécommandes.
    let acces: [AccesDuParc]

    var id: String { cle }
    /// Un nom que personne ne connaît se DIT, une fois, sur sa ligne (`TextesBadgesCS.porteur`).
    var titre: String { TextesBadgesCS.porteur(nom) }
    /// Faux pour le porteur que personne ne connaît : dépliés, ses accès ne redisent pas son tiret un à un.
    var nomme: Bool { nom != FormatsDuSite.tiret }

    /// Le parc rangé sous ses porteurs, au rang servi, les accès sans personne à la fin.
    static func par(_ parc: [AccesDuParc]) -> [GroupeDuParc] {
        GroupeParCle.ranger(parc.sorted(by: AccesDuParc.parPorteur), cle: \.porteurCle).map { groupe in
            GroupeDuParc(
                cle: groupe.cle, nom: groupe.elements[0].porteurNom,
                acces: TypeAcces.allCases.flatMap { type in groupe.elements.filter { $0.type == type } })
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
    /// Le porteur se cherche sous le nom que sa ligne DIT : « non renseigné » trouve celui qui n'en a pas.
    func groupes(_ parc: [AccesDuParc]) -> [GroupeDuParc] {
        GroupeDuParc.par(
            parc.filter { acces in
                let nom = TextesBadgesCS.porteur(acces.porteurNom)
                return (type == nil || acces.type == type)
                    && Recherche.contientTousLesMots([acces.code, nom, acces.lotLibelle], recherche)
            })
    }

    /// La clé du porteur ouvert : deux homonymes ne s'ouvrent pas ensemble.
    func ouvert(_ groupes: [GroupeDuParc]) -> String? {
        porteur.ouvertOuSeul(groupes) { $0.cle == $1 }?.cle
    }

    mutating func basculer(_ groupe: GroupeDuParc, parmi groupes: [GroupeDuParc]) {
        porteur = ouvert(groupes) == groupe.cle ? .replie : .ouvert(groupe.cle)
    }

    /// Le porteur d'un accès qu'on vient d'enregistrer s'ouvre (#943) ; ce qui le cacherait s'efface, et rien d'autre.
    mutating func montrer(_ cle: String, dans parc: [AccesDuParc]) {
        if !groupes(parc).contains(where: { $0.cle == cle }) { (recherche, type) = ("", nil) }
        porteur = .ouvert(cle)
    }
}
