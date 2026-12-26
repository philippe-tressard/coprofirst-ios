// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Le retour d'un lot et les commentaires d'un bail par le client GÉNÉRÉ (#820) : routes déclarées au-dessus du
/// plancher (`AU_DESSUS_DU_PLANCHER`, porte `VersionContrat.retourDeLot`).
extension ServiceAPI: ServiceRetourDeLot {
    func lotsARendre(_ installation: Installation) async throws -> [LotARendre] {
        switch try await appeler({ try await client(installation.adresse).getBailleurMesLotsARendre() }) {
        case .ok(let ok): return try ok.body.json.map(LotARendre.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func rendre(lot: Int, motif: MotifDuRetour, commentaire: String?, dans installation: Installation) async throws {
        guard let servi = Components.Schemas.MotifRetour(rawValue: motif.rawValue) else {
            throw ErreurService.inattendue(422)
        }
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurMesLotsLouesLotIdRendre(
                path: .init(lotId: lot), body: .json(.init(commentaire: commentaire, motif: servi)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func locatairesSansBail(_ installation: Installation) async throws -> [LocataireSansBail] {
        switch try await appeler({ try await client(installation.adresse).getBailleurLocatairesSansBail() }) {
        case .ok(let ok): return try ok.body.json.map(LocataireSansBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func retirer(_ locataire: LocataireSansBail, commentaire: String?, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurLotsLotIdLocatairesLocataireIdRetirer(
                path: .init(lotId: locataire.lot, locataireId: locataire.id),
                body: .json(.init(commentaire: commentaire)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func commenter(bail: Int, _ commentaire: String, par lecteur: LecteurDesBaux, dans installation: Installation)
        async throws {
        switch lecteur {
        case .conseil: try await commenterEnConseil(bail, commentaire, installation)
        case .bailleur: try await commenterEnBailleur(bail, commentaire, installation)
        case .locataire: try await commenterEnLocataire(bail, commentaire, installation)
        }
    }

    func lotsRendus(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws -> [LotRendu] {
        switch lecteur {
        case .conseil: try await rendusVusDuConseil(installation)
        case .bailleur: try await rendusVusDuBailleur(installation)
        case .locataire: try await rendusVusDuLocataire(installation)
        }
    }

    private func commenterEnConseil(_ bail: Int, _ commentaire: String, _ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivantsBailIdCommentaires(
                path: .init(bailId: bail), body: .json(.init(commentaire: commentaire)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    private func commenterEnBailleur(_ bail: Int, _ commentaire: String, _ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurBauxBailIdCommentaires(
                path: .init(bailId: bail), body: .json(.init(commentaire: commentaire)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    private func commenterEnLocataire(_ bail: Int, _ commentaire: String, _ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurMesLocationsBailIdCommentaires(
                path: .init(bailId: bail), body: .json(.init(commentaire: commentaire)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    private func rendusVusDuConseil(_ installation: Installation) async throws -> [LotRendu] {
        switch try await appeler({ try await client(installation.adresse).getBailleurLotsRendusDuConseil() }) {
        case .ok(let ok): return try ok.body.json.map(LotRendu.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func rendusVusDuBailleur(_ installation: Installation) async throws -> [LotRendu] {
        switch try await appeler({ try await client(installation.adresse).getBailleurLotsRendus() }) {
        case .ok(let ok): return try ok.body.json.map(LotRendu.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func rendusVusDuLocataire(_ installation: Installation) async throws -> [LotRendu] {
        switch try await appeler({ try await client(installation.adresse).getBailleurMesLotsRendus() }) {
        case .ok(let ok): return try ok.body.json.map(LotRendu.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}

// Les mêmes branchements pour le service réel et l'API simulée.

extension LotARendre {
    init(_ servi: Components.Schemas.LotARendre) {
        self.init(lot: servi.lotId, peutRendre: servi.peutRendre, refus: servi.refus?.nulSiVide)
    }
}

extension LocataireSansBail {
    init(_ servi: Components.Schemas.LocataireSansBail) {
        self.init(lot: servi.lotId, lotNom: servi.lotNom, id: servi.locataireId, nom: servi.locataireNomAffiche)
    }
}

extension LotRendu {
    init(_ servi: Components.Schemas.LotSansBailOut) {
        self.init(
            cle: servi.cle, lot: servi.lotNom, locataire: servi.locataire?.nulSiVide,
            historique: servi.historique.map(GesteDuBail.init))
    }
}
