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
    /// Ce locataire, nommé par le serveur (`locataire_nom`, contrat 3.41.0, au-dessus du plancher, #758).
    var locataireNom: String?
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

    /// La personne extérieure qui l'a en main (`personne_exterieure`, contrat 3.18.0, au-dessus
    /// du plancher, #720) : sans porteur, le badge reste au lot ; une mention la nomme.
    var personneExterieure: PersonneExterieure?

    /// La dernière modification (`modifie_le`, contrat 3.16.0, #719) : `nil` quand le serveur ne la sait pas.
    var modifieLe: Date?
    /// Qui l'a faite (`modifie_par_nom`) : `nil` avant le 18/12/2026, ou quand le serveur ne la sait pas.
    var modifiePar: String?

    /// Ce que l'accès ouvre, à montrer : le lieu servi (`""` → rien).
    var lieu: String? { LieuServi.lieu(perimetreLibelle) }

    /// « Chez le locataire — Prénom NOM », sans le nom quand le serveur ne le sert pas ; rien ailleurs.
    var chezQui: String? {
        guard chezLocataire else { return nil }
        return [TextesAcces.chezLeLocataire, locataireNom].compactMap { $0 }.joined(separator: Separateur.tiret)
    }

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
        // Le corps gardé : la personne extérieure s'y relit au-dessus du plancher (contrat 3.18.0, #720).
        async let vigiks = appeler { try await CorpsServi.garder { try await client.getAccesAdminVigiks() } }
        async let telecommandes = appeler {
            try await CorpsServi.garder { try await client.getAccesAdminTelecommandes() }
        }
        return try Self.lus(.vigik, await vigiks) + Self.lus(.telecommande, await telecommandes)
    }

    func ecarts(_ type: TypeAcces, _ installation: Installation) async throws -> [ConstatDuLot] {
        let client = client(installation.adresse)
        switch type {
        case .vigik:
            switch try await appeler({ try await client.getAccesAdminConstatsBadges() }) {
            case .ok(let ok): return try ok.body.json.map(ConstatDuLot.init)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        case .telecommande:
            switch try await appeler({ try await client.getAccesAdminConstatsTelecommandes() }) {
            case .ok(let ok): return try ok.body.json.map(ConstatDuLot.init)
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
    /// Un accès servi, par le type généré — le MÊME branchement pour le service réel et l'API
    /// simulée. L'exception du conseil, le commentaire et le prestataire sont au contrat depuis
    /// 3.14.0 (coprofirst#3702), au plancher depuis v3.158.1 (#686). Une liste à la fois : les
    /// numéros des badges et des télécommandes se chevauchent.
    init(_ type: TypeAcces, _ acces: Components.Schemas.AccesAdminOut) {
        self.init(
            type: type, numero: acces.id, code: acces.code, porteurNom: acces.porteurNom,
            porteurRang: acces.porteurRang, porteurId: acces.porteurId,
            porteurSansCompte: acces.porteurSansCompte ?? false, lotLibelle: acces.lotLibelle,
            statut: acces.statut.brute,
            chezLocataire: acces.chezLocataire, perimetreLibelle: acces.perimetreLibelle)
        parUnPrestataire = acces.prestataireId != nil
        modifieLe = acces.modifieLe
        modifiePar = acces.modifieParNom.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap {
            $0.isEmpty ? nil : $0
        }
        exceptionCS = acces.exceptionCs ?? false
        // Absent s'il est vide ou blanc : rien ne s'affiche (coprofirst#3702, v3.158.0).
        commentaire = acces.commentaire
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Une liste servie, par le type généré — le MÊME branchement pour le service réel et
    /// l'API simulée. `corps` : la liste telle que servie, où se relit la personne extérieure
    /// (contrat 3.18.0, #720) ; au plancher, aucune mention.
    static func lus(_ type: TypeAcces, _ generes: [Components.Schemas.AccesAdminOut], corps: Data?) -> [AccesDuParc] {
        let servis = AccesServisAuDessus(corps: corps)
        return generes.map { lu in
            var acces = AccesDuParc(type, lu)
            acces.personneExterieure = servis.personne(lu.id)
            acces.locataireNom = servis.locataireNom(lu.id)
            return acces
        }
    }
}

#if DEBUG
extension ServiceSimule: ServiceBadgesCS {
    func parc(_ installation: Installation) async throws -> [AccesDuParc] {
        try await Task.sleep(for: .milliseconds(350))
        let parc = try FixturesBadgesCS.parcLu()
        // Sous le contrat 3.18.0, pas de personne extérieure (#720) ; sous 3.41.0, pas de nom du locataire (#758).
        return parc.map { acces in
            var plancher = acces
            if !installation.sert(.personneExterieure) { plancher.personneExterieure = nil }
            if !installation.sert(.badgesDesBaux) { plancher.locataireNom = nil }
            return plancher
        }
    }

    func ecarts(_ type: TypeAcces, _ installation: Installation) async throws -> [ConstatDuLot] {
        try await Task.sleep(for: .milliseconds(200))
        return try FixturesBadgesCS.ecartsLus(type)
    }
}
#endif
