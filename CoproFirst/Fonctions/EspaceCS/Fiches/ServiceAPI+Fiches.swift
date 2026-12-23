// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Les fiches du conseil par le client GÉNÉRÉ (#746, #765) : ses routes sont déclarées au-dessus du
/// plancher (`AU_DESSUS_DU_PLANCHER`, porte `VersionContrat.fiches`).
extension ServiceAPI: ServiceFiches {
    func rechercherFiches(_ criteres: CriteresFiches, dans installation: Installation) async throws -> FichesTrouvees {
        let demande = Operations.GetAdminFichesRecherche.Input.Query(
            objet: criteres.objet, batiment: criteres.batiment.flatMap(Int.init),
            etage: criteres.etage.flatMap(Int.init), nature: criteres.nature, lien: criteres.lien,
            bail: criteres.bail, badge: criteres.badge, aVerifier: criteres.aVerifier)
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminFichesRecherche(query: demande)
        }
        switch sortie {
        case .ok(let ok): return FichesTrouvees(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func fichePersonne(_ compte: Int, dans installation: Installation) async throws -> FicheDePersonne {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminFichesPersonnesCompteId(path: .init(compteId: compte))
        }
        switch sortie {
        case .ok(let ok): return FicheDePersonne(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func ficheLot(_ lot: Int, dans installation: Installation) async throws -> FicheDeLot {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminFichesLotsLotId(path: .init(lotId: lot))
        }
        switch sortie {
        case .ok(let ok): return FicheDeLot(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func ficheSansCompte(_ reference: String, dans installation: Installation) async throws -> FicheSansCompte {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminFichesSansCompteReference(
                path: .init(reference: reference))
        }
        switch sortie {
        case .ok(let ok): return FicheSansCompte(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}
