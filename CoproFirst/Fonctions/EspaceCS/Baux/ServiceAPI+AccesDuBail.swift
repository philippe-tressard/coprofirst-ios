// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Les badges d'un bail par le client GÉNÉRÉ (#754) : routes déclarées au-dessus du plancher
/// (`AU_DESSUS_DU_PLANCHER`, porte `VersionContrat.accesDuBail`).
extension ServiceAPI: ServiceAccesDuBail {
    func accesDuLot(bail: Int, dans installation: Installation) async throws -> [AccesDuBail] {
        let sortie = try await appeler {
            try await client(installation.adresse).getBailleurArrivantsBailIdAcces(path: .init(bailId: bail))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(AccesDuBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func remettre(_ badges: BadgesDesignes, bail: Int, dans installation: Installation) async throws {
        guard !badges.vide else { return }
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivantsBailIdRemettreAcces(
                path: .init(bailId: bail), body: .json(.init(badges)))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func rendre(_ badges: BadgesDesignes?, bail: Int, dans installation: Installation) async throws
        -> [AccesDuBail] {
        // Des listes vides reprennent TOUT : seul `nil`, « Tout récupérer », les envoie.
        if let badges, badges.vide { return [] }
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivantsBailIdRendreAcces(
                path: .init(bailId: bail), body: .json(.init(badges ?? BadgesDesignes([]))))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(AccesDuBail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func badgesDesBaux(vusPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [Int: [AccesDuBail]] {
        let client = client(installation.adresse)
        switch lecteur {
        case .conseil:
            switch try await appeler({ try await client.getBailleurAccesDesBauxDuConseil() }) {
            case .ok(let ok): return AccesDuBail.parBail(try ok.body.json)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        case .bailleur:
            switch try await appeler({ try await client.getBailleurAccesDesBaux() }) {
            case .ok(let ok): return AccesDuBail.parBail(try ok.body.json)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
    }

    func historique(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [RemiseAcces] {
        let client = client(installation.adresse)
        switch lecteur {
        case .conseil:
            let sortie = try await appeler {
                try await client.getBailleurArrivantsBailIdAccesHistorique(path: .init(bailId: bail))
            }
            switch sortie {
            case .ok(let ok): return try ok.body.json.map(RemiseAcces.init)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        case .bailleur:
            let sortie = try await appeler {
                try await client.getBailleurBauxBailIdAccesHistorique(path: .init(bailId: bail))
            }
            switch sortie {
            case .ok(let ok): return try ok.body.json.map(RemiseAcces.init)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
    }
}

extension Components.Schemas.TransfertAccesIn {
    fileprivate init(_ badges: BadgesDesignes) {
        self.init(tcIds: badges.telecommandes, vigikIds: badges.vigiks)
    }
}

extension AccesDuBail {
    /// Un badge servi — le MÊME branchement pour le service réel et l'API simulée.
    init(_ acces: Components.Schemas.AccesOut) {
        self.init(
            numero: acces.id, type: acces._type, code: acces.code, statut: acces.statut.brute,
            lotId: acces.lotId, lot: acces.lotLabel, typeDuLot: acces.lotLibelleType,
            chezLocataire: acces.chezLocataire, bailId: acces.bailId, transferable: acces.eligibleTransfert ?? false,
            recommande: acces.recommande ?? false, motif: acces.motifNonEligible)
    }

    static func parBail(_ servis: [Components.Schemas.AccesDuBailOut]) -> [Int: [AccesDuBail]] {
        Dictionary(
            servis.map { ($0.bailId, $0.acces.map(AccesDuBail.init)) }, uniquingKeysWith: { premier, _ in premier })
    }
}

extension RemiseAcces {
    init(_ remise: Components.Schemas.RemiseAccesOut) {
        self.init(
            type: remise._type, code: remise.code, geste: remise.geste, auteur: remise.auteur?.nulSiVide,
            le: remise.le)
    }
}
