// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

#if DEBUG
/// Le plan simulé : les étages de Camille, inventés.
extension ServiceSimule: ServicePlan {
    func mesNiveaux(_ installation: Installation) async throws -> [EtagePlan] {
        try await Task.sleep(for: .milliseconds(300))
        return try FixturesPlan.etages()
    }
}
#endif
