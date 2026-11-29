// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Les TV du compte par le client GÉNÉRÉ (`TelevisionDemandee`, `TelevisionLue`, contrat
/// 2.18.0, au-dessus du plancher). Un code inconnu, un compte à 8 TV : la phrase du serveur.
extension ServiceAPI: ServiceTelevisions {
    func televisions(dans installation: Installation) async throws -> [TelevisionDuCompte] {
        let sortie = try await appeler { try await client(installation.adresse).getTelevisions() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(TelevisionDuCompte.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func appairerTelevision(_ saisie: SaisieTelevision, dans installation: Installation) async throws -> String {
        let corps = Components.Schemas.TelevisionDemandee(codeCourt: saisie.lettres, nom: saisie.nomSaisi)
        let sortie = try await appeler { try await client(installation.adresse).postTelevisions(body: .json(corps)) }
        switch sortie {
        case .created(let cree): return try cree.body.json.nom
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func retirerTelevision(_ id: Int, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteTelevisionsTelevisionId(path: .init(televisionId: id))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}
