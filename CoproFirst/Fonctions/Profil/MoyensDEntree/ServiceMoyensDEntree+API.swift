// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

extension ServiceAPI: ServiceMoyensDEntree {
    func moyensDEntree(_ installation: Installation) async throws -> [MoyenDEntree] {
        let client = client(installation.adresse)
        let passkeys: [MoyenDEntree]
        switch try await appeler({ try await client.getAuthPasskeys() }) {
        case .ok(let ok): passkeys = try ok.body.json.map(MoyenDEntree.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
        switch try await appeler({ try await client.getAuthIdentites() }) {
        case .ok(let ok): return passkeys + (try ok.body.json.map(MoyenDEntree.init))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func repondreAuxMoyens(
        motDePasse: String, garder: [MoyenDEntree], retirer: [MoyenDEntree], dans installation: Installation
    ) async throws -> ProfilResidence {
        let client = client(installation.adresse)
        let corps = Components.Schemas.Revue(
            garder: garder.map(\.designe), motDePasse: motDePasse, retirer: retirer.map(\.designe))
        let servie = try await appeler {
            try await CorpsServi.garder { try await client.postAuthMoyensDEntreeRevue(body: .json(corps)) }
        }
        switch servie.sortie {
        case .ok(let ok): return ProfilResidence(try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension MoyenDEntree {
    var designe: Components.Schemas.MoyenDesigne {
        .init(genre: genre == .passkey ? .passkey : .identite, id: numero)
    }
}
