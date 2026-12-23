// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// « Mes lots & accès » par le client GÉNÉRÉ — toutes les réponses sont typées depuis
/// le contrat 1.5.0 (coprofirst v3.66.0, #2507) : plus aucune relecture à la main.
extension ServiceAPI: ServiceAcces {
    func mesLots(_ installation: Installation) async throws -> [LotDuCompte] {
        let sortie = try await appeler { try await client(installation.adresse).getLotsMesLots() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(LotDuCompte.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func monBail(_ installation: Installation) async throws -> BailDuLocataire? {
        do {
            // Le corps gardé : la date d'entrée inconnue s'y relit au-dessus du plancher (contrat 3.41.0, #756).
            let servie = try await CorpsServi.garder { try await client(installation.adresse).getBailleurMonBail() }
            switch servie.sortie {
            case .ok(let ok): return BailDuLocataire.lu(try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _):
                if statut == 404 { return nil }
                throw ErreurService.depuisLecture(statut)
            }
        } catch let erreur as ClientError where erreur.response?.status == .ok {
            // « Pas de bail » est un 200 qui porte `null` (#1459) : le décodage typé
            // le refuse, ce n'est pas une erreur.
            if ClientCoproFirst.cause(erreur) is DecodingError { return nil }
            throw ErreurService.depuis(ClientCoproFirst.cause(erreur))
        } catch let erreur as ErreurService {
            throw erreur
        } catch {
            throw ErreurService.depuis(ClientCoproFirst.cause(error))
        }
    }

    func baux(_ installation: Installation, tous: Bool) async throws -> [Bail] {
        let client = client(installation.adresse)
        if tous {
            let servie = try await appeler { try await CorpsServi.garder { try await client.getBailleurTousLesBaux() } }
            switch servie.sortie {
            case .ok(let ok): return Bail.lus(try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
        let servie = try await appeler { try await CorpsServi.garder { try await client.getBailleurMesBaux() } }
        switch servie.sortie {
        case .ok(let ok): return Bail.lus(try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func mesAcces(_ type: TypeAcces, dans installation: Installation) async throws -> [AccesDetenu] {
        let client = client(installation.adresse)
        // Le corps gardé : la personne extérieure et `peut_confier` (contrat 3.18.0, #720), la note
        // pour l'occupant et la date (contrat 3.27.0) s'y relisent au-dessus du plancher. Le type d'un accès est celui de la ROUTE appelée :
        // `AccesPorteur` ne le porte pas.
        switch type {
        case .vigik:
            let servie = try await appeler { try await CorpsServi.garder { try await client.getAccesMesVigiks() } }
            switch servie.sortie {
            case .ok(let ok): return AccesDetenu.lus(.vigik, try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        case .telecommande:
            let servie = try await appeler {
                try await CorpsServi.garder { try await client.getAccesMesTelecommandes() }
            }
            switch servie.sortie {
            case .ok(let ok): return AccesDetenu.lus(.telecommande, try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
    }

    func accesRecus(_ installation: Installation) async throws -> [AccesDetenu] {
        let sortie = try await appeler {
            try await client(installation.adresse).getBailleurMesAccesRecus()
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(AccesDetenu.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func demander(_ demande: DemandeAcces, dans installation: Installation) async throws {
        guard let lot = demande.lotId else { throw ErreurService.refus(.init(phrase: TextesAcces.choisirUnLot)) }
        let motif = demande.motif.trimmingCharacters(in: .whitespacesAndNewlines)
        let corps = Components.Schemas.CommandeAccesCreate(
            lotId: lot, motif: motif.isEmpty ? nil : motif, quantite: demande.quantite, _type: demande.type.rawValue)
        let sortie = try await appeler {
            try await client(installation.adresse).postAccesCommandes(body: .json(corps))
        }
        switch sortie {
        case .created: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func declarer(_ type: TypeAcces, code: String, dans installation: Installation) async throws -> Bool {
        let corps = Components.Schemas.DeclarerBadgeBody(code: code, _type: type.rawValue)
        let sortie = try await appeler {
            try await client(installation.adresse).postAccesDeclarerBadge(body: .json(corps))
        }
        switch sortie {
        case .created(let cree):
            return try cree.body.json.importResolu
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func signalerPerdu(_ acces: AccesDetenu, dans installation: Installation) async throws {
        let client = client(installation.adresse)
        let statut: Int?
        if acces.type == TypeAcces.telecommande.rawValue {
            let sortie = try await appeler {
                try await client.patchAccesTelecommandesTcIdPerdu(
                    path: .init(tcId: acces.id), body: .json(.init()))
            }
            switch sortie {
            case .ok: statut = nil
            case .unprocessableContent: statut = 422
            case .undocumented(let code, let reponse): throw await Self.refus(code, reponse)
            }
        } else {
            let sortie = try await appeler {
                try await client.patchAccesVigiksVigikIdPerdu(
                    path: .init(vigikId: acces.id), body: .json(.init()))
            }
            switch sortie {
            case .ok: statut = nil
            case .unprocessableContent: statut = 422
            case .undocumented(let code, let reponse): throw await Self.refus(code, reponse)
            }
        }
        if let statut { throw ErreurService.inattendue(statut) }
    }

    func recupererAcces(bail: Int, dans installation: Installation) async throws -> [AccesDetenu] {
        let sortie = try await appeler {
            try await client(installation.adresse).postBailleurBauxBailIdRecupererAcces(
                path: .init(bailId: bail))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(AccesDetenu.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension ObjetRemis {
    init(_ objet: Components.Schemas.ObjetOut) {
        self.init(
            id: objet.id, type: objet._type.brute, libelle: objet.libelle, quantite: objet.quantite,
            reference: objet.reference, statut: objet.statut.brute, remisLe: objet.remisLe,
            renduLe: objet.renduLe)
    }
}

extension ConstatDuLot {
    /// Un constat servi (`Constat`) : celui d'un lot, ou un écart du parc (#3702) — ce qu'il
    /// cite sans lot compris (`objets`, au plancher depuis v3.158.1, #686).
    init(_ lu: Components.Schemas.Constat) {
        self.init(code: lu.code, gravite: lu.gravite, message: lu.message, lots: lu.lots ?? [], objets: lu.objets ?? [])
    }
}

extension LotDuCompte {
    init(_ lu: Components.Schemas.LotRead) {
        self.init(
            id: lu.id, numero: lu.numero, type: lu._type, typeAppartement: lu.typeAppartement, etage: lu.etage,
            superficie: lu.superficie, batimentNom: lu.batimentNom, typeLien: lu.typeLien,
            numeroUsage: lu.numeroUsage,
            perimetres: (lu.perimetres ?? []).map { PerimetreDuLot(libelle: $0.libelle, relation: $0.relation) },
            alertes: (lu.alertes ?? []).map(ConstatDuLot.init),
            libelleTypeComplet: lu.libelleTypeComplet, etageLibelle: lu.etageLibelle,
            nomCourant: lu.nomCourant?.nulSiVide,
            designationReglement: lu.designationReglement?.nulSiVide, nomServi: lu.nomDuLot?.nulSiVide)
    }
}

extension AccesDetenu {
    /// Un accès DÉTENU (`/acces/mes-vigiks`, `/acces/mes-telecommandes`) : son type est
    /// celui de la route qui l'a servi.
    init(_ acces: Components.Schemas.AccesPorteur, type: TypeAcces) {
        self.init(
            id: acces.id, code: acces.code, statut: acces.statut.brute, type: type.rawValue,
            chezLocataire: acces.chezLocataire, bailId: acces.bailId, lotId: acces.lotId, lotLibelle: acces.lotLibelle)
    }

    /// Une liste DÉTENUE, par le type généré — le MÊME branchement pour le service réel et
    /// l'API simulée. `corps` : la liste telle que servie, où se relisent la personne
    /// extérieure et `peut_confier` (contrat 3.18.0, #720), la note du conseil pour l'occupant et
    /// la date de la dernière modification (contrat 3.27.0, coprofirst#3849) ; au plancher, rien
    /// de tout cela.
    static func lus(_ type: TypeAcces, _ generes: [Components.Schemas.AccesPorteur], corps: Data?) -> [AccesDetenu] {
        let servis = AccesServisAuDessus(corps: corps)
        return generes.map { lu in
            var acces = AccesDetenu(lu, type: type)
            acces.personneExterieure = servis.personne(lu.id)
            acces.peutConfier = servis.peutConfier(lu.id)
            acces.noteOccupant = servis.noteOccupant(lu.id)
            acces.modifieLe = servis.modifieLe(lu.id)
            return acces
        }
    }

    /// Un accès CONFIÉ par un bailleur (`AccesOut`, qui porte son type).
    init(_ acces: Components.Schemas.AccesOut) {
        self.init(
            id: acces.id, code: acces.code, statut: acces.statut.brute, type: acces._type,
            chezLocataire: acces.chezLocataire, bailId: acces.bailId, lotId: acces.lotId)
    }
}

extension BailDuLocataire {
    /// Le bail servi, l'étage en clair (#127) et le nom affiché du bailleur (#135) compris
    /// — le MÊME branchement pour le service réel et l'API simulée.
    init(_ bail: Components.Schemas.BailLocataireOut) {
        self.init(
            id: bail.id, statut: bail.statut.brute, lotBatimentNom: bail.lotBatimentNom,
            lotNumero: bail.lotNumero, lotType: bail.lotType, lotTypeAppartement: bail.lotTypeAppartement,
            lotEtage: bail.lotEtage, lotSuperficie: bail.lotSuperficie, dateEntree: bail.dateEntree,
            dateSortiePrevue: bail.dateSortiePrevue, bailleurPrenom: bail.bailleurPrenom,
            bailleurNom: bail.bailleurNom, bailleurEmail: bail.bailleurEmail,
            bailleurTelephone: bail.bailleurTelephone, lotEtageLibelle: bail.lotEtageLibelle,
            bailleurNomServi: bail.bailleurNomAffiche)
    }

    private struct LotNomme: Decodable { let lotNom: String? }

    /// Le bail servi, et ce que son corps dit au-dessus du plancher : la date d'entrée inconnue, le nom du lot.
    static func lu(_ servi: Components.Schemas.BailLocataireOut, corps: Data?) -> BailDuLocataire {
        var bail = BailDuLocataire(servi)
        bail.entreeConnue = EntreeDuBail.connue(corps: corps)
        bail.lotNom = Relecture.auDessusDuPlancher(LotNomme.self, corps: corps)?.lotNom?.nulSiVide
        return bail
    }
}
