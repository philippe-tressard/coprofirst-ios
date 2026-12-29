// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// La demande de suppression simulée : lue des fixtures, changée par les gestes de CE
/// service. Comme le serveur : « refuse » comme mot de passe est refusé (400), une
/// seconde demande ouverte aussi (409) ; retirer sans demande, 404. À une installation qui efface aussitôt
/// (`-contrat 4.39.0`), « dernier » est refusé comme le dernier administrateur ; la démonstration
/// (`-demonstration`) garde le compte, toute autre l'efface.
extension ServiceSimule: ServiceSuppressionCompte {
    func etatSuppression(_ installation: Installation) async throws -> EtatSuppressionCompte {
        try await Task.sleep(for: .milliseconds(250))
        return try modifierSimule(depuis: servi(installation)) { $0 }
    }

    /// Ce que sert cette installation, selon son contrat.
    private func servi(_ installation: Installation) -> () throws -> EtatSuppressionCompte {
        if installation.sert(.suppressionImmediate) { return FixturesSuppressionCompte.etatImmediatLu }
        return FixturesSuppressionCompte.etatLu
    }

    func demanderSuppression(_ saisie: SaisieSuppression, dans installation: Installation) async throws
        -> DemandeSuppressionCompte {
        try await Task.sleep(for: .milliseconds(300))
        if saisie.motDePasse == "refuse" { throw ErreurService.refus(.init(phrase: "Mot de passe incorrect.")) }
        if saisie.immediat {
            if saisie.motDePasse == "dernier" {
                throw ErreurService.refus(.init(phrase: FixturesSuppressionCompte.dernierAdministrateur))
            }
            return try FixturesSuppressionCompte.traitee(efface: installation.demonstration != true)
        }
        let demande = try FixturesSuppressionCompte.demandeLue()
        return try modifierSimule(depuis: servi(installation)) { etat in
            if etat.demande != nil {
                throw ErreurService.refus(.init(phrase: "Une demande de suppression est déjà en cours."))
            }
            etat.demande = demande
            return demande
        }
    }

    func retirerDemandeSuppression(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try modifierSimule(depuis: servi(installation)) { etat in
            guard etat.demande != nil else { throw ErreurService.depuisLecture(404) }
            etat.demande = nil
        }
    }
}
#endif
