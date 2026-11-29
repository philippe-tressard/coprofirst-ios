// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

// La seule lecture d'un élément du Fil servi (`FluxItem` de GET /flux). Deux lecteurs : le
// service de l'iPhone (`ServiceAPI.fil`) et l'Apple TV du compte (#443), qui compile ce
// fichier nommément (`project.yml`).
extension ElementDuFil {
    init(item: Components.Schemas.FluxItem) {
        let meta = item.meta?.additionalProperties.value ?? [:]
        let lu = MetaDuFil(meta: item.meta?.additionalProperties)
        // Un nombre JSON peut arriver entier ou flottant selon le décodeur.
        func entier(_ cle: String) -> Int? {
            (meta[cle] as? Int) ?? (meta[cle] as? Double).map { Int($0) }
        }
        self.init(
            id: "\(item._type):\(item.id ?? "\(item.date.timeIntervalSince1970)")",
            type: item._type,
            date: item.date,
            titre: item.titre,
            detail: item.detail,
            badges: item.badges ?? [],
            publicationUrgente: (meta["urgente"] as? Bool) ?? false,
            statut: meta["statut"] as? String,
            meConcerne: item.meConcerne ?? false,
            cible: .pour(
                type: item._type,
                meta: .init(
                    ticketId: entier("ticket_id"), sondageId: entier("sondage_id"), documentId: entier("document_id"),
                    fichierNom: meta["fichier_nom"] as? String),
                lien: item.lien),
            echeance: EcheanceDuFil(meta: item.meta?.additionalProperties)
        )
        jourServi = item.jour
        lienServi = item.lien
        poser(lu)
    }
}
