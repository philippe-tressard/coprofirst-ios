// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
extension ServiceSimule: ServiceMoyensDEntree {
    func moyensDEntree(_ installation: Installation) async throws -> [MoyenDEntree] {
        try await Task.sleep(for: .milliseconds(300))
        try exigerSession(installation)
        return try FixturesMoyens.lus()
    }

    /// Le mot de passe « refuse » se refuse, comme au rôle sous preuve.
    func repondreAuxMoyens(
        motDePasse: String, garder: [MoyenDEntree], retirer: [MoyenDEntree], dans installation: Installation
    ) async throws -> ProfilResidence {
        try await Task.sleep(for: .milliseconds(300))
        if motDePasse == "refuse" { throw ErreurService.refus(.init(phrase: "Mot de passe actuel incorrect.")) }
        profilSimule.moyensARevoir = false
        return profilSimule
    }
}
#endif
