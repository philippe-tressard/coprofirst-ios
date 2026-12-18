// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que l'onglet « Badges & télécommandes » demande à une installation (#15) : le
/// parc de la copropriété, badges Vigik et télécommandes confondus — un RÉFÉRENTIEL
/// qu'on consulte (`pages-roles.ts`). Le serveur refuse ces routes à qui n'est pas du
/// conseil. Ce qu'un accès ouvre se dit par l'arbre des périmètres (`ServicePerimetres`).
protocol ServiceBadgesCS: ServicePerimetres {
    /// GET /acces/admin/vigiks et /acces/admin/telecommandes.
    func parc(_ installation: Installation) async throws -> [AccesDuParc]
    /// Les écarts d'un type d'accès à sa règle (#3702) : GET /acces/admin/constats-badges, ou
    /// /acces/admin/constats-telecommandes — au-dessus du plancher : l'écran ne le demande
    /// que pour les types d'`EcartsDuParc.types(servis:)`.
    func ecarts(_ type: TypeAcces, _ installation: Installation) async throws -> [ConstatDuLot]
}

extension ContexteOnglet {
    var serviceBadges: (any ServiceBadgesCS)? { service as? any ServiceBadgesCS }
}

/// Un badge ou une télécommande de la copropriété (`AccesAdminOut`).
struct AccesDuParc: Hashable, Sendable, Identifiable {
    let type: TypeAcces
    let numero: Int
    var code: String
    var porteurNom: String
    /// Le rang du porteur affiché, nom PUIS prénom, comparable entre Vigik et
    /// télécommandes (#55) : le tri « par porteur » le lit, jamais `porteurNom` (qui
    /// commence par le prénom). Le serveur le calcule parmi toutes les personnes connues,
    /// comptes et fichier des lots (contrat 3.10.0, coprofirst#3607) ; sans personne à
    /// nommer, il suit le dernier.
    var porteurRang: Int
    var porteurId: Int?
    /// Nommé par le fichier des lots, faute de compte (`porteur_sans_compte`, contrat
    /// 3.10.0, #659, au plancher depuis v3.155.0) : une pastille, comme le site.
    var porteurSansCompte = false
    var lotLibelle: String?
    var statut: String
    var chezLocataire: Bool
    /// Ce qu'il ouvre, nommé par le serveur (`perimetre_libelle`, contrat 1.24.0, #130).
    var perimetreLibelle: String?
    /// Détenu par un prestataire du carnet (`prestataire_id`, contrat 3.14.0, au-dessus du
    /// plancher, coprofirst-ios#690) : `porteurNom` le nomme, une pastille le dit, comme le site.
    var parUnPrestataire = false
    /// Une exception décidée par le conseil (`exception_cs`, contrat 3.14.0, #3702) : ce qu'il
    /// ouvre s'écarte exprès de la règle de la copropriété.
    var exceptionCS = false
    /// Le commentaire du conseil (`commentaire`, contrat 3.14.0, #3702) — servi au conseil
    /// seul, jamais au porteur (`AccesDetenu` ne le porte pas).
    var commentaire: String?

    /// Ce que l'accès ouvre, à montrer : le lieu servi (`""` → rien).
    var lieu: String? { LieuServi.lieu(perimetreLibelle) }

    var id: String { "\(type.rawValue)-\(numero)" }

    /// L'ordre « par porteur » du site : le rang servi, SEUL (#659). Le serveur range le
    /// stock en dernier ; trier à part les lignes sans `porteurId` rejetait en fin les
    /// badges du lot sans détenteur.
    static func parPorteur(_ a: AccesDuParc, _ b: AccesDuParc) -> Bool {
        a.porteurRang < b.porteurRang
    }
}

extension ServiceAPI: ServiceBadgesCS {
    func parc(_ installation: Installation) async throws -> [AccesDuParc] {
        let client = client(installation.adresse)
        // Le corps gardé : l'exception, le commentaire et le prestataire s'y relisent
        // au-dessus du plancher (#3702, coprofirst-ios#690).
        async let vigiks = appeler { try await CorpsServi.garder { try await client.getAccesAdminVigiks() } }
        async let telecommandes = appeler {
            try await CorpsServi.garder { try await client.getAccesAdminTelecommandes() }
        }
        return try Self.lus(.vigik, await vigiks) + Self.lus(.telecommande, await telecommandes)
    }

    func ecarts(_ type: TypeAcces, _ installation: Installation) async throws -> [ConstatDuLot] {
        let client = client(installation.adresse)
        // Le corps gardé : `objets` s'y relit au-dessus du plancher (contrat 3.15.0, #691).
        switch type {
        case .vigik:
            let servie = try await appeler {
                try await CorpsServi.garder { try await client.getAccesAdminConstatsBadges() }
            }
            switch servie.sortie {
            case .ok(let ok): return ConstatDuLot.lus(try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        case .telecommande:
            let servie = try await appeler {
                try await CorpsServi.garder { try await client.getAccesAdminConstatsTelecommandes() }
            }
            switch servie.sortie {
            case .ok(let ok): return ConstatDuLot.lus(try ok.body.json, corps: servie.corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
    }

    private static func lus(
        _ type: TypeAcces, _ servie: (sortie: Operations.GetAccesAdminVigiks.Output, corps: Data?)
    ) throws -> [AccesDuParc] {
        switch servie.sortie {
        case .ok(let ok): return AccesDuParc.lus(type, try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private static func lus(
        _ type: TypeAcces, _ servie: (sortie: Operations.GetAccesAdminTelecommandes.Output, corps: Data?)
    ) throws -> [AccesDuParc] {
        switch servie.sortie {
        case .ok(let ok): return AccesDuParc.lus(type, try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}

extension AccesDuParc {
    init(_ type: TypeAcces, _ acces: Components.Schemas.AccesAdminOut) {
        self.init(
            type: type, numero: acces.id, code: acces.code, porteurNom: acces.porteurNom,
            porteurRang: acces.porteurRang, porteurId: acces.porteurId,
            porteurSansCompte: acces.porteurSansCompte ?? false, lotLibelle: acces.lotLibelle,
            statut: acces.statut.brute,
            chezLocataire: acces.chezLocataire, perimetreLibelle: acces.perimetreLibelle)
    }

    /// Une liste servie, par le type généré — le MÊME branchement pour le service réel et
    /// l'API simulée. `corps` : la liste telle que servie, où se relisent les champs du
    /// contrat 3.14.0 (#3702, coprofirst-ios#690). Une liste à la fois : les numéros des
    /// badges et des télécommandes se chevauchent. Au plancher, rien ne s'y lit : ni
    /// pastille ni commentaire.
    static func lus(_ type: TypeAcces, _ generes: [Components.Schemas.AccesAdminOut], corps: Data?) -> [AccesDuParc] {
        let relus = Relecture.auDessusDuPlancher([ChampsAccesDuParc].self, corps: corps) ?? []
        let champs = Dictionary(relus.map { ($0.id, $0) }, uniquingKeysWith: { premier, _ in premier })
        return generes.map { lu in
            var acces = AccesDuParc(type, lu)
            let servis = champs[lu.id]
            acces.parUnPrestataire = servis?.prestataireId != nil
            acces.exceptionCS = servis?.exceptionCs ?? false
            // Absent s'il est vide ou blanc : rien ne s'affiche (coprofirst#3702, v3.158.0).
            acces.commentaire = servis?.commentaire
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : $0 }
            return acces
        }
    }
}

/// Ce que `AccesAdminOut` sert au-dessus du plancher (contrat 3.14.0, coprofirst#3698) :
/// relu dans le corps servi (`CorpsServi.garder`), tous les champs facultatifs.
struct ChampsAccesDuParc: Decodable, Sendable {
    let id: Int
    let prestataireId: Int?
    let exceptionCs: Bool?
    let commentaire: String?
}

extension ConstatDuLot {
    /// Les écarts servis, et ce que chacun cite sans lot relu dans le corps (`objets`,
    /// contrat 3.15.0, #691) : le service réel et l'API simulée. `Constat` n'a pas d'`id` : la
    /// relecture se range par position, la même liste ; une longueur qui diffère, rien.
    static func lus(_ generes: [Components.Schemas.Constat], corps: Data?) -> [ConstatDuLot] {
        let servis = Relecture.auDessusDuPlancher([ChampsConstat].self, corps: corps)
        let objets = servis?.count == generes.count ? servis?.map { $0.objets ?? [] } : nil
        return generes.enumerated().map { rang, lu in
            var constat = ConstatDuLot(lu)
            constat.objets = objets?[rang] ?? []
            return constat
        }
    }
}

/// Ce qu'un constat sert au-dessus du plancher (contrat 3.15.0, #691).
struct ChampsConstat: Decodable, Sendable {
    let objets: [String]?
}

#if DEBUG
extension ServiceSimule: ServiceBadgesCS {
    func parc(_ installation: Installation) async throws -> [AccesDuParc] {
        try await Task.sleep(for: .milliseconds(350))
        return try FixturesBadgesCS.parcLu()
    }

    /// Comme un serveur antérieur au contrat 3.14.0 : sans porte ouverte, la route des
    /// télécommandes n'existe pas (404).
    func ecarts(_ type: TypeAcces, _ installation: Installation) async throws -> [ConstatDuLot] {
        try await Task.sleep(for: .milliseconds(200))
        guard EcartsDuParc.types(servis: installation).contains(type) else { throw ErreurService.depuisLecture(404) }
        return try FixturesBadgesCS.ecartsLus(type)
    }
}
#endif
