// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

/// Les lots que le nom d'une personne ne suffit pas à lui attribuer (coprofirst#4231, #873) : le fichier du syndic
/// n'y met que son nom de famille, ou quelqu'un d'autre a le même nom et le même prénom. Proposés au conseil, qui
/// dit lesquels sont à elle, en lisant qui d'autre porte ce nom.
struct LotsDuNom: Hashable, Sendable {
    var lots: [LotPropose] = []
    var porteurs: [Porteur] = []

    /// Une autre personne du même nom, et ses lots.
    struct Porteur: Hashable, Sendable {
        let nom: String
        let lots: [String]
        /// Du même prénom aussi.
        var identique = false
    }

    var homonyme: Bool { porteurs.contains(where: \.identique) }
}

/// Une ligne du fichier des lots proposée au conseil pour un compte, jamais appliquée : au nom de la société
/// déclarée, ou au seul nom de famille.
struct LotPropose: Hashable, Sendable, Identifiable {
    /// La ligne du fichier des lots.
    let id: Int
    let nomDuLot: String
    let nomDuFichier: String
}

extension LotPropose {
    init(_ lue: Components.Schemas.LigneProposee) {
        self.init(id: lue.importId, nomDuLot: lue.nomDuLot, nomDuFichier: lue.nomDuFichier)
    }
}

extension LotsDuNom {
    init(_ lus: Components.Schemas.LotsDuNom) {
        self.init(
            lots: lus.lignes.map(LotPropose.init),
            porteurs: lus.porteurs.map { .init(nom: $0.nomAffiche, lots: $0.lots, identique: $0.identique) })
    }
}

/// Au-dessus du plancher (contrat 4.33.0) : un écran ne l'appelle que par `Installation.lotsDuNom(par:)`.
protocol ServiceLotsDuNom: Sendable {
    /// GET /admin/utilisateurs/{id}/lots-du-nom.
    func lotsDuNom(duCompte compte: Int, dans installation: Installation) async throws -> LotsDuNom
    /// POST …/lots-du-nom/confirmer, sur un compte actif : rend les lots qui restent proposés.
    func confirmer(
        lotsDuNom lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> LotsDuNom
}

extension Installation {
    /// Le service des lots à confirmer, si la session le réalise ET que la résidence le sert.
    func lotsDuNom(par service: any Sendable) -> (any ServiceLotsDuNom)? {
        sert(.lotsDuNom) ? service as? any ServiceLotsDuNom : nil
    }
}

extension ServiceAPI: ServiceLotsDuNom {
    func lotsDuNom(duCompte compte: Int, dans installation: Installation) async throws -> LotsDuNom {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminUtilisateursUtilisateurIdLotsDuNom(
                path: .init(utilisateurId: compte))
        }
        switch sortie {
        case .ok(let ok): return LotsDuNom(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func confirmer(
        lotsDuNom lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> LotsDuNom {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminUtilisateursUtilisateurIdLotsDuNomConfirmer(
                path: .init(utilisateurId: compte), body: .json(.init(importIds: lignes)))
        }
        switch sortie {
        case .ok(let ok): return LotsDuNom(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}
