// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// La suppression simulée : « refuse » comme mot de passe est refusé (400), « dernier » comme le dernier
/// administrateur ; la démonstration (`-demonstration`) garde le compte, toute autre l'efface.
/// `-demande-suppression` : une demande déposée avant attend, qui se retire (404 sans demande).
extension ServiceSimule: ServiceSuppressionCompte {
    func etatSuppression(_ installation: Installation) async throws -> EtatSuppressionCompte {
        try await Task.sleep(for: .milliseconds(250))
        var etat = try FixturesSuppressionCompte.etatLu()
        if demandeDeSuppressionDeposee { etat.demande = try FixturesSuppressionCompte.demandeLue() }
        return etat
    }

    func demanderSuppression(_ saisie: SaisieSuppression, dans installation: Installation) async throws
        -> DemandeSuppressionCompte {
        try await Task.sleep(for: .milliseconds(300))
        if saisie.motDePasse == "refuse" { throw ErreurService.refus(.init(phrase: "Mot de passe incorrect.")) }
        if saisie.motDePasse == "dernier" {
            throw ErreurService.refus(.init(phrase: FixturesSuppressionCompte.dernierAdministrateur))
        }
        return try FixturesSuppressionCompte.traitee(efface: installation.demonstration != true)
    }

    func retirerDemandeSuppression(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        guard demandeDeSuppressionDeposee else { throw ErreurService.depuisLecture(404) }
        demandeDeSuppressionDeposee = false
    }
}
#endif
