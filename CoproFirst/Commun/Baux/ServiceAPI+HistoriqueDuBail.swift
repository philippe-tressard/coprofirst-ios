// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// L'historique d'un bail par le client GÉNÉRÉ (#767) : routes déclarées au-dessus du plancher
/// (`AU_DESSUS_DU_PLANCHER`, porte `VersionContrat.historiqueDuBail`).
extension ServiceAPI: ServiceHistoriqueDuBail {
    func historiqueDuBail(_ bail: Int, vuPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [GesteDuBail] {
        switch lecteur {
        case .conseil: try await gestesVusDuConseil(bail, installation)
        case .bailleur: try await gestesVusDuBailleur(bail, installation)
        case .locataire: try await gestesVusDuLocataire(bail, installation)
        }
    }

    func bauxSupprimes(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [BailSupprime] {
        switch lecteur {
        case .conseil: try await supprimesVusDuConseil(installation)
        case .bailleur: try await supprimesVusDuBailleur(installation)
        case .locataire: try await supprimesVusDuLocataire(installation)
        }
    }

    func mesLocations(_ installation: Installation) async throws -> [Location] {
        switch try await appeler({ try await client(installation.adresse).getBailleurMesLocations() }) {
        case .ok(let ok): return try ok.body.json.map(Location.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func gestesVusDuConseil(_ bail: Int, _ installation: Installation) async throws -> [GesteDuBail] {
        let client = client(installation.adresse)
        switch try await appeler({ try await client.getBailleurArrivantsBailIdHistorique(path: .init(bailId: bail)) }) {
        case .ok(let ok): return try ok.body.json.map(GesteDuBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func gestesVusDuBailleur(_ bail: Int, _ installation: Installation) async throws -> [GesteDuBail] {
        let client = client(installation.adresse)
        switch try await appeler({ try await client.getBailleurBauxBailIdHistorique(path: .init(bailId: bail)) }) {
        case .ok(let ok): return try ok.body.json.map(GesteDuBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func gestesVusDuLocataire(_ bail: Int, _ installation: Installation) async throws -> [GesteDuBail] {
        let client = client(installation.adresse)
        let sortie = try await appeler {
            try await client.getBailleurMesLocationsBailIdHistorique(path: .init(bailId: bail))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(GesteDuBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func supprimesVusDuConseil(_ installation: Installation) async throws -> [BailSupprime] {
        let client = client(installation.adresse)
        switch try await appeler({ try await client.getBailleurBauxSupprimesDuConseil() }) {
        case .ok(let ok): return try ok.body.json.map(BailSupprime.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func supprimesVusDuBailleur(_ installation: Installation) async throws -> [BailSupprime] {
        let client = client(installation.adresse)
        switch try await appeler({ try await client.getBailleurBauxSupprimes() }) {
        case .ok(let ok): return try ok.body.json.map(BailSupprime.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func supprimesVusDuLocataire(_ installation: Installation) async throws -> [BailSupprime] {
        let client = client(installation.adresse)
        switch try await appeler({ try await client.getBailleurMesLocationsSupprimees() }) {
        case .ok(let ok): return try ok.body.json.map(BailSupprime.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}

// Les mêmes branchements pour le service réel et l'API simulée.

extension GesteDuBail {
    init(_ servi: Components.Schemas.GesteBailOut) {
        self.init(
            texte: servi.texte, commentaire: servi.commentaire?.nulSiVide, precisions: servi.precisions ?? [],
            auteur: servi.auteur?.nulSiVide, le: servi.le)
    }
}

extension BailSupprime {
    init(_ servi: Components.Schemas.BailSupprimeOut) {
        self.init(
            id: servi.bailId, lot: servi.lotNom, supprimeLe: servi.supprimeLe,
            historique: servi.historique.map(GesteDuBail.init))
    }
}
