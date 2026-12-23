// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Les fiches du conseil simulées (#746). La recherche ne refait pas les règles du serveur (qui a un bail, un
/// badge, un lien) : elle ne restreint qu'à ce que ses lignes servent, le nombre à vérifier.
/// Les filtres envoyés se prouvent sur la requête (`FichesCSTests`).
extension ServiceSimule: ServiceFiches {
    func rechercherFiches(_ criteres: CriteresFiches, dans installation: Installation) async throws -> FichesTrouvees {
        try await Task.sleep(for: .milliseconds(300))
        var trouvees = try FixturesFiches.trouvees(criteres.objet)
        if criteres.aVerifier { trouvees.lignes.removeAll { $0.aVerifier == 0 } }
        return trouvees
    }

    func fichePersonne(_ compte: Int, dans installation: Installation) async throws -> FicheDePersonne {
        try await Task.sleep(for: .milliseconds(300))
        guard let fiche = try FixturesFichesPersonne.fiche(compte) else { throw ErreurService.depuisLecture(404) }
        return fiche
    }

    func ficheLot(_ lot: Int, dans installation: Installation) async throws -> FicheDeLot {
        try await Task.sleep(for: .milliseconds(300))
        guard let fiche = try FixturesFichesLot.fiche(lot) else { throw ErreurService.depuisLecture(404) }
        return fiche
    }

    func ficheSansCompte(_ reference: String, dans installation: Installation) async throws -> FicheSansCompte {
        try await Task.sleep(for: .milliseconds(300))
        guard let fiche = try FixturesFichesSansCompte.fiche(reference) else {
            throw ErreurService.depuisLecture(404)
        }
        return fiche
    }
}
#endif
