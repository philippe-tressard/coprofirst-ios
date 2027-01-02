// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Les gestes du conseil sur le parc (#943, `BadgesCopropriete.svelte`) : enregistrer un accès, le corriger, retirer
/// une ligne saisie par erreur (l'administration seule, au serveur), exporter un type — et les trois lectures
/// dont la feuille a besoin et que le reste de l'app ne demande pas.
protocol ServiceGestesDuParc: Sendable {
    /// GET /acces/admin/choix-acces : ce que chaque type peut ouvrir.
    func ouverturesPermises(_ installation: Installation) async throws -> [TypeAcces: OuverturesPermises]
    /// GET /admin/fiches/recherche?objet=lots : les lots, leur copropriétaire devant.
    func lotsNommes(_ installation: Installation) async throws -> [LotDuParc]
    /// GET /acces/admin/portes-proposees : ce que les lots du porteur justifient, et pourquoi.
    func portesProposees(_ demande: DemandeDePortes, dans installation: Installation) async throws -> [PorteProposee]
    /// POST /acces/admin/{type}, ou PATCH /acces/admin/{type}/{id} quand `numero` est dit. Rend la clé du porteur
    /// devenu (`porteur_cle`) : le reste se relit dans le parc, que cette réponse ne sert pas en entier.
    func enregistrer(_ saisie: SaisieAcces, numero: Int?, dans installation: Installation) async throws -> String
    /// DELETE /acces/admin/{type}/{id}, définitif.
    func supprimer(_ acces: AccesDuParc, dans installation: Installation) async throws
    /// GET /acces/admin/{type}/export.xlsx : tout le parc d'un type, dans un fichier protégé.
    func classeur(_ type: TypeAcces, dans installation: Installation) async throws -> URL
}

/// Ce qu'un type d'accès peut ouvrir (`ChoixAccesOut`) : des codes au rang servi — aucun, la résidence ne
/// restreint rien — ; son défaut se déduit-il du lot ?
struct OuverturesPermises: Hashable, Sendable {
    let codes: [String]
    let suitLeLot: Bool
}

/// Une porte que les lots justifient, et la raison servie.
struct PorteProposee: Hashable, Sendable, Identifiable {
    let code: String
    let raison: String
    var id: String { code }
}

/// De qui et de quoi la proposition se déduit ; sans l'un ni l'autre, il n'y a rien à demander.
struct DemandeDePortes: Hashable, Sendable {
    let porteur: Int?
    let lot: Int?

    init?(porteur: Int?, lot: Int?) {
        guard porteur != nil || lot != nil else { return nil }
        self.porteur = porteur
        self.lot = lot
    }
}

extension ServiceAPI: ServiceGestesDuParc {
    func ouverturesPermises(_ installation: Installation) async throws -> [TypeAcces: OuverturesPermises] {
        let sortie = try await appeler { try await client(installation.adresse).getAccesAdminChoixAcces() }
        switch sortie {
        case .ok(let ok):
            let servies = try ok.body.json.additionalProperties
            return Dictionary(
                uniqueKeysWithValues: TypeAcces.allCases.compactMap { type in
                    servies[type.rawValue].map { (type, OuverturesPermises($0)) }
                })
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func lotsNommes(_ installation: Installation) async throws -> [LotDuParc] {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminFichesRecherche(query: .init(objet: .lots))
        }
        switch sortie {
        case .ok(let ok): return LotDuParc.lus(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func portesProposees(_ demande: DemandeDePortes, dans installation: Installation) async throws -> [PorteProposee] {
        let sortie = try await appeler {
            try await client(installation.adresse).getAccesAdminPortesProposees(
                query: .init(porteurId: demande.porteur, lotId: demande.lot))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map { PorteProposee(code: $0.code, raison: $0.raison) }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func enregistrer(_ saisie: SaisieAcces, numero: Int?, dans installation: Installation) async throws -> String {
        let client = client(installation.adresse)
        let type = saisie.type.rawValue
        guard let numero else {
            let sortie = try await appeler {
                try await client.postAccesAdminTypeCle(path: .init(typeCle: type), body: .json(saisie.corps))
            }
            switch sortie {
            case .created(let cree): return try cree.body.json.porteurCle
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        }
        let sortie = try await appeler {
            try await client.patchAccesAdminTypeCleObjetId(
                path: .init(objetId: numero, typeCle: type), body: .json(saisie.corps))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.porteurCle
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func supprimer(_ acces: AccesDuParc, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteAccesAdminTypeCleObjetId(
                path: .init(objetId: acces.numero, typeCle: acces.type.rawValue))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func classeur(_ type: TypeAcces, dans installation: Installation) async throws -> URL {
        let client = client(installation.adresse)
        let octets: Data
        do {
            switch try await client.getAccesAdminTypeCleExportXlsx(path: .init(typeCle: type.rawValue)) {
            case .ok(let ok): octets = try await Data(collecting: ok.body.binary, upTo: LectureGardee.plafond)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        } catch {
            // Le serveur dit « classeur Excel », le contrat « octets » : le client refuse, et l'erreur porte le corps.
            octets = try await Self.octetsServis { throw error }
        }
        // Les noms et les lots de toute la résidence : effacé au lancement suivant, comme ce que l'Espace CS ouvre.
        return try Fichiers.ecrire(octets, nom: type.classeur, racine: Fichiers.Copie.consultees.adresse)
    }
}

extension OuverturesPermises {
    init(_ lu: Components.Schemas.ChoixAccesOut) { self.init(codes: lu.codes, suitLeLot: lu.suitLeLot) }
}

extension TypeAcces {
    /// Le nom du classeur : le type, comme le site (`nom_date`), le jour en plus — deux exports ne se recouvrent pas.
    var classeur: String { "\(rawValue)-\(FormatsDuSite.jourISO(.now)).xlsx" }  // langue : interne
}
