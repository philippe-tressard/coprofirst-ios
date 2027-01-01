// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Des éléments réunis sous une clé (`parCle` du site) : un bloc par clé, dans l'ordre d'arrivée de son
/// premier élément, ses éléments dedans dans l'ordre servi. Les baux d'une personne (#767), les accès d'un
/// porteur (#929) : la clé se choisit chez l'appelant, le rangement s'écrit ici une fois.
struct GroupeParCle<Un: Hashable>: Hashable {
    let cle: String
    var elements: [Un]

    static func ranger(_ elements: [Un], cle: (Un) -> String) -> [GroupeParCle<Un>] {
        var groupes: [GroupeParCle<Un>] = []
        for element in elements {
            let sienne = cle(element)
            if let i = groupes.firstIndex(where: { $0.cle == sienne }) {
                groupes[i].elements.append(element)
            } else {
                groupes.append(GroupeParCle(cle: sienne, elements: [element]))
            }
        }
        return groupes
    }
}
