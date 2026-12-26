// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

extension ServiceAPI: ServicePlanLots {
    func schemaEnCoupe(_ installation: Installation) async throws -> SchemaDeCoupe {
        let sortie = try await appeler { try await client(installation.adresse).getLotsSchemaCoupe() }
        switch sortie {
        case .ok(let ok): return try SchemaDeCoupe(ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func niveauxDuPlan(_ installation: Installation) async throws -> [NiveauResume] {
        let sortie = try await appeler { try await client(installation.adresse).getPlanNiveaux() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(NiveauResume.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func niveauDuPlan(_ id: Int, dans installation: Installation) async throws -> EtagePlan {
        let sortie = try await appeler {
            try await client(installation.adresse).getPlanNiveauxNiveauId(path: .init(niveauId: id))
        }
        switch sortie {
        case .ok(let ok):
            guard let etage = try EtagePlan(.init(ok.body.json)) else { throw ErreurService.inattendue(200) }
            return etage
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func planDeResidence(_ installation: Installation) async throws -> PlanDeResidence? {
        let sortie = try await appeler { try await client(installation.adresse).getPlan() }
        switch sortie {
        case .ok(let ok): return try PlanDeResidence(ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}
