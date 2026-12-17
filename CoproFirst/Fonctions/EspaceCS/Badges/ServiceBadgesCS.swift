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
    /// nommer, il suit le dernier — au plancher aussi, pour toute ligne sans compte.
    var porteurRang: Int
    var porteurId: Int?
    /// Nommé par le fichier des lots, faute de compte (`porteur_sans_compte`, contrat
    /// 3.10.0, #659) : une pastille, comme le site. Au-dessous, la mention est dans le nom.
    var porteurSansCompte = false
    var lotLibelle: String?
    var statut: String
    var chezLocataire: Bool
    /// Ce qu'il ouvre, nommé par le serveur (`perimetre_libelle`, contrat 1.24.0, #130).
    var perimetreLibelle: String?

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
        // Le corps gardé : `porteur_sans_compte` s'y relit au-dessus du plancher (#659).
        async let vigiks = appeler { try await CorpsServi.garder { try await client.getAccesAdminVigiks() } }
        async let telecommandes = appeler {
            try await CorpsServi.garder { try await client.getAccesAdminTelecommandes() }
        }
        return try Self.lus(.vigik, await vigiks) + Self.lus(.telecommande, await telecommandes)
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
            porteurRang: acces.porteurRang, porteurId: acces.porteurId, lotLibelle: acces.lotLibelle,
            statut: acces.statut.brute,
            chezLocataire: acces.chezLocataire, perimetreLibelle: acces.perimetreLibelle)
    }

    /// Une liste servie, par le type généré — le MÊME branchement pour le service réel et
    /// l'API simulée. `corps` : la liste telle que servie, où se relit
    /// `porteur_sans_compte` au-dessus du plancher (#659). Une liste à la fois : les
    /// numéros des badges et des télécommandes se chevauchent.
    static func lus(_ type: TypeAcces, _ generes: [Components.Schemas.AccesAdminOut], corps: Data?) -> [AccesDuParc] {
        let champs = Relecture.auDessusDuPlancher(parLigne: ChampsAccesDuParc.self, corps: corps)
        return generes.map { lu in
            var acces = AccesDuParc(type, lu)
            acces.porteurSansCompte = champs[lu.id]?.porteurSansCompte ?? false
            return acces
        }
    }
}

/// Ce que `AccesAdminOut` sert au-dessus du plancher (contrat 3.10.0, coprofirst#3609) :
/// relu dans le corps servi (`CorpsServi.garder`), tous les champs facultatifs.
struct ChampsAccesDuParc: Decodable, Identifiable, Sendable {
    let id: Int
    let porteurSansCompte: Bool?
}

#if DEBUG
extension ServiceSimule: ServiceBadgesCS {
    func parc(_ installation: Installation) async throws -> [AccesDuParc] {
        try await Task.sleep(for: .milliseconds(350))
        return try FixturesBadgesCS.parcLu()
    }
}
#endif
