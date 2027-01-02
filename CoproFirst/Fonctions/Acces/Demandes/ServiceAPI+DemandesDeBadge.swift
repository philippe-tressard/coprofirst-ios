// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

extension ServiceAPI: ServiceDemandesDeBadge {
    func conditionsDeDemande(lot: Int, dans installation: Installation) async throws -> ConditionsDemande {
        let sortie = try await appeler {
            try await client(installation.adresse).getAccesCommandesConditions(query: .init(lotId: lot))
        }
        switch sortie {
        case .ok(let ok): return ConditionsDemande(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func mesDemandes(_ installation: Installation) async throws -> [DemandeSuivie] {
        let sortie = try await appeler { try await client(installation.adresse).getAccesMesCommandes() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(DemandeSuivie.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func listeVerifiee(_ demande: Int, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postAccesMesCommandesCommandeIdListeVerifiee(
                path: .init(commandeId: demande))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}
