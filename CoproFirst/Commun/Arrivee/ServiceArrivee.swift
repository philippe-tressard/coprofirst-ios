// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

/// Ce qu'une personne dit de son arrivée ou de son achat, et ce que le conseil en fait (contrat 4.28.0, #837).
/// Au-dessus du plancher : un écran ne l'appelle que derrière `installation.sert(.arriveeDeclaree)`. Chaque geste
/// rend la déclaration telle qu'elle est ensuite.
protocol ServiceArrivee: Sendable {
    /// GET /auth/mon-arrivee.
    func monArrivee(_ installation: Installation) async throws -> ArriveeDeclaree
    /// PUT /auth/mon-arrivee : remplace TOUTES les réponses ; une réponse absente est effacée.
    func repondre(_ envoyee: SaisieArrivee.Envoyee, dans installation: Installation) async throws -> ArriveeDeclaree
    /// GET /admin/utilisateurs/{id}/arrivee.
    func arrivee(duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree
    /// PUT /admin/utilisateurs/{id}/arrivee, sur les réponses LUES (`version`) : 409 si elles ont changé.
    func completer(
        _ envoyee: SaisieArrivee.Envoyee, version: String, duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree
    /// POST …/arrivee/traiter : un bien, ou toute la déclaration (`nil`).
    func traiter(bien: Int?, duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree
    /// POST …/societe/confirmer : rattache ces lots au compte, une fois validé.
    func confirmer(
        lotsDeSociete lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree
}

extension Installation {
    /// Le service de l'arrivée, si la session le réalise ET que la résidence le sert.
    func arrivees(par service: any Sendable) -> (any ServiceArrivee)? {
        sert(.arriveeDeclaree) ? service as? any ServiceArrivee : nil
    }
}

extension ServiceAPI: ServiceArrivee {
    func monArrivee(_ installation: Installation) async throws -> ArriveeDeclaree {
        let sortie = try await appeler { try await client(installation.adresse).getAuthMonArrivee() }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func repondre(_ envoyee: SaisieArrivee.Envoyee, dans installation: Installation) async throws -> ArriveeDeclaree {
        let corps = Components.Schemas.ArriveeSaisie(
            achat: envoyee.achat, achatAPlusieurs: envoyee.aPlusieurs, ancienCoproprietaire: envoyee.ancien,
            biens: envoyee.biensDuContrat, dateArrivee: envoyee.date, emmenage: envoyee.emmenage,
            nomInterphone: envoyee.interphone, societe: envoyee.societe)
        let sortie = try await appeler {
            try await client(installation.adresse).putAuthMonArrivee(body: .json(corps))
        }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func arrivee(duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree {
        let sortie = try await appeler {
            try await client(installation.adresse).getAdminUtilisateursUtilisateurIdArrivee(
                path: .init(utilisateurId: compte))
        }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func completer(
        _ envoyee: SaisieArrivee.Envoyee, version: String, duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree {
        let corps = Components.Schemas.ArriveeCompletee(
            achat: envoyee.achat, achatAPlusieurs: envoyee.aPlusieurs, ancienCoproprietaire: envoyee.ancien,
            biens: envoyee.biensDuContrat, dateArrivee: envoyee.date, emmenage: envoyee.emmenage,
            nomInterphone: envoyee.interphone, societe: envoyee.societe, version: version)
        let sortie = try await appeler {
            try await client(installation.adresse).putAdminUtilisateursUtilisateurIdArrivee(
                path: .init(utilisateurId: compte), body: .json(corps))
        }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func traiter(bien: Int?, duCompte compte: Int, dans installation: Installation) async throws -> ArriveeDeclaree {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminUtilisateursUtilisateurIdArriveeTraiter(
                path: .init(utilisateurId: compte), body: .json(.init(bienId: bien)))
        }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func confirmer(
        lotsDeSociete lignes: [Int], duCompte compte: Int, dans installation: Installation
    ) async throws -> ArriveeDeclaree {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminUtilisateursUtilisateurIdSocieteConfirmer(
                path: .init(utilisateurId: compte), body: .json(.init(importIds: lignes)))
        }
        switch sortie {
        case .ok(let ok): return ArriveeDeclaree(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension SaisieArrivee.Envoyee {
    fileprivate var biensDuContrat: [Components.Schemas.BienSaisi] {
        biens.map { bien in
            let nature: Components.Schemas.NatureBien =
                switch bien.nature {
                case .logement: .logement
                case .cave: .cave
                case .parking: .parking
                }
            return .init(nature: nature, numero: bien.numero)
        }
    }
}
