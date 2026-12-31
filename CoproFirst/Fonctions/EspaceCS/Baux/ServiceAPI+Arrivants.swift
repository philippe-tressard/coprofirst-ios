// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Les arrivants du conseil par le client GÉNÉRÉ (#723) : les routes `/bailleur/arrivants*`.
extension ServiceAPI: ServiceArrivants {
    func bauxDuConseil(_ installation: Installation) async throws -> [Bail] {
        let servie = try await appeler {
            try await CorpsServi.garder { try await client(installation.adresse).getBailleurBauxDuConseil() }
        }
        switch servie.sortie {
        case .ok(let ok): return Bail.lus(try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func tousLesLots(_ installation: Installation) async throws -> [LotDuCompte] {
        let sortie = try await appeler { try await client(installation.adresse).getLotsAdminTous() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map { LotDuCompte($0) }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func enregistrer(_ arrivant: SaisieArrivant, dans installation: Installation) async throws -> [Bail] {
        let envoye = arrivant.envoye
        let corps = Components.Schemas.ArrivantCreate(
            dateEntree: envoye.entree, dateSortiePrevue: envoye.sortiePrevue,
            locataireEmail: envoye.courriel, locataireId: envoye.compte, locataireNom: envoye.nom,
            locatairePrenom: envoye.prenom, locataireTelephone: envoye.telephone, lotIds: envoye.lotIds)
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivants(body: .json(corps))
        }
        switch sortie {
        case .created(let cree): return try cree.body.json.map(Bail.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func corriger(bail: Int, _ envoyee: CorrectionBail.Envoyee, dans installation: Installation) async throws {
        let dateEntree: String? = if case .le(let jour) = envoyee.entree { jour } else { nil }
        let corps = Components.Schemas.BailUpdate(
            dateEntree: dateEntree, dateSortiePrevue: envoyee.sortiePrevue,
            locataireEmail: envoyee.coordonnees?.courriel,
            locataireNom: envoyee.coordonnees?.nom, locatairePrenom: envoyee.coordonnees?.prenom,
            locataireTelephone: envoyee.coordonnees?.telephone)
        let sortie = try await CorpsEnvoye.completer(avec: envoyee.ajouts) {
            try await appeler {
                try await client(installation.adresse).patchBailleurArrivantsBailId(
                    path: .init(bailId: bail), body: .json(corps))
            }
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func terminer(bail: Int, le jour: String?, dans installation: Installation) async throws -> Bail {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivantsBailIdTerminer(
                path: .init(bailId: bail), body: .json(.init(dateSortieReelle: jour)))
        }
        switch sortie {
        case .ok(let ok): return Bail(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func accueillir(bail: Int, auGroupe: Bool, dans installation: Installation) async throws -> Bool {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurArrivantsBailIdBienvenue(
                path: .init(bailId: bail), body: .json(.init(partagerWhatsapp: auGroupe)))
        }
        switch sortie {
        case .created(let cree): return try cree.body.json.whatsapp
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

/// Un bail tel que les deux familles de routes le servent : `BailOut` (bailleur et copropriétaire) et
/// `BailArrivantOut` (le conseil, où `bailleur_id` peut manquer, et qui seul nomme le bailleur, #906). Les autres
/// champs sont les mêmes : UN seul branchement (`Bail.init(_:)`), jamais une copie par schéma.
protocol BailServi {
    var id: Int { get }
    var lotId: Int { get }
    var statut: Components.Schemas.StatutBail { get }
    var locataireId: Int? { get }
    var locatairePrenom: String? { get }
    var locataireNom: String? { get }
    var locataireEmail: String? { get }
    var locataireTelephone: String? { get }
    var dateEntree: String { get }
    var dateSortiePrevue: String? { get }
    var dateSortieReelle: String? { get }
    var notes: String? { get }
    var objets: [Components.Schemas.ObjetOut]? { get }
    var locataireNomAffiche: String { get }
    var bailleurNomAffiche: String? { get }
}

extension Components.Schemas.BailOut: BailServi {
    /// Un bailleur ne lit que ses baux : son propre nom ne lui apprendrait rien.
    var bailleurNomAffiche: String? { nil }
}
extension Components.Schemas.BailArrivantOut: BailServi {}

extension Bail {
    /// Un bail servi — le MÊME branchement pour le service réel et l'API simulée.
    init(_ bail: some BailServi) {
        self.init(
            id: bail.id, lotId: bail.lotId, statut: bail.statut.brute, locataireId: bail.locataireId,
            locatairePrenom: bail.locatairePrenom, locataireNom: bail.locataireNom,
            locataireEmail: bail.locataireEmail, locataireTelephone: bail.locataireTelephone,
            dateEntree: bail.dateEntree, dateSortiePrevue: bail.dateSortiePrevue,
            dateSortieReelle: bail.dateSortieReelle, notes: bail.notes,
            objets: (bail.objets ?? []).map(ObjetRemis.init), locataireNomServi: bail.locataireNomAffiche)
        bailleurNomServi = bail.bailleurNomAffiche
    }
}

extension CorrectionBail.Envoyee {
    /// Ce que le type généré du corps tait. Le serveur ne lit que les champs ENVOYÉS (`model_fields_set`) : un champ
    /// vidé, une sortie décochée ou une date d'entrée dite inconnue part en `null` explicite, comme le site.
    fileprivate var ajouts: [String: String?] {
        var ajouts: [String: String?] = [:]
        if entree == .inconnue { ajouts["date_entree"] = .some(nil) }
        if avecLaSortie, sortiePrevue == nil { ajouts["date_sortie_prevue"] = .some(nil) }
        if let coordonnees {
            if coordonnees.prenom == nil { ajouts["locataire_prenom"] = .some(nil) }
            if coordonnees.courriel == nil { ajouts["locataire_email"] = .some(nil) }
            if coordonnees.telephone == nil { ajouts["locataire_telephone"] = .some(nil) }
        }
        return ajouts
    }
}
