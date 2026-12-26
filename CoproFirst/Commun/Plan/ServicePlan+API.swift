// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

extension ServiceAPI: ServicePlan {
    func mesNiveaux(_ installation: Installation) async throws -> [EtagePlan] {
        let sortie = try await appeler { try await client(installation.adresse).getPlanMesNiveaux() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.compactMap(EtagePlan.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}
