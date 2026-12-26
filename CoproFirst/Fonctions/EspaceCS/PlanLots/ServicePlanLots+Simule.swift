// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

#if DEBUG
extension ServiceSimule: ServicePlanLots {
    func schemaEnCoupe(_ installation: Installation) async throws -> SchemaDeCoupe {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesPlanLots.schema()
    }

    func niveauxDuPlan(_ installation: Installation) async throws -> [NiveauResume] {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesPlanLots.resumes()
    }

    func niveauDuPlan(_ id: Int, dans installation: Installation) async throws -> EtagePlan {
        try await Task.sleep(for: .milliseconds(300))
        guard let etage = try FixturesPlanLots.niveau(id) else { throw ErreurService.depuisLecture(404) }
        return etage
    }

    func planDeResidence(_ installation: Installation) async throws -> PlanDeResidence? {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesPlanLots.residence()
    }
}
#endif
