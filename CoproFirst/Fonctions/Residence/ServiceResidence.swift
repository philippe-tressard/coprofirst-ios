// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que « Ma résidence » demande à une installation — le service du menu, dans
/// son dossier : `Session/` et `Donnees/` ne grossissent pas (motif des sessions
/// parallèles de #10). Réalisé par le client généré et par l'API simulée ; un test
/// vérifie à la compilation que les deux s'y conforment.
protocol ServiceResidence: ServicePerimetres {
    /// La Fiche, en une vague : copropriété, bâtiments, règles, trois rubriques de
    /// documents, diagnostics et annexes. `nil` : la fiche n'a jamais été saisie (`GET
    /// /copropriete` en 404, `COPROPRIETE_ABSENTE`) — l'état vide du site, pas une erreur (#645).
    func fiche(_ installation: Installation) async throws -> ContenuFiche?
    /// GET /diagnostics/rapports/{id}/télécharger : le rapport, écrit sur le disque.
    func rapport(_ id: Int, nom: String, dans installation: Installation) async throws -> URL
    /// GET /carnet-entretien, filtré par périmètre (`nil` : toute la résidence), rangé par équipement.
    func carnet(perimetre: String?, dans installation: Installation) async throws -> ContenuCarnet
    /// GET /reglement/acces : l'administration a-t-elle ouvert l'assistant aux
    /// copropriétaires ? `false` masque l'onglet, comme sur le site.
    func accesReglement(_ installation: Installation) async throws -> Bool
    /// GET /reglement et GET /reglement/questions.
    func reglement(_ installation: Installation) async throws -> (EtatReglement, [QuestionReglement])
    /// POST /reglement/questions : l'assistant lit le règlement et répond.
    func poser(_ question: String, dans installation: Installation) async throws -> QuestionReglement
}

extension ServiceCoproFirst {
    /// Le service du menu, quand la réalisation le porte (les deux le portent).
    var residence: (any ServiceResidence)? { self as? any ServiceResidence }
}

extension ServiceAPI: ServiceResidence {
    func fiche(_ installation: Installation) async throws -> ContenuFiche? {
        let client = client(installation.adresse)
        @Sendable
        func documents(_ categorie: String? = nil, annexes: String? = nil) async throws -> [DocumentResidence] {
            let sortie = try await appeler {
                try await client.getDocuments(query: .init(categorie: categorie, annexesDe: annexes))
            }
            switch sortie {
            case .ok(let ok): return try ok.body.json.map(DocumentResidence.init(lu:))
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
        async let copropriete = appeler { try await client.getCopropriete() }
        async let batiments = appeler { try await client.getCoproprieteBatiments() }
        // Une rubrique qui échoue ne vide pas les autres (#522 du site), et ne passe pas pour vide (#936).
        async let regles = Result.tentee { try await reglesDeLaResidence(client) }
        async let diagnostics = Result.tentee { try await typesDeDiagnostics(client) }
        async let plans = Result.tentee { try await documents("plan_residence") }
        async let reglements = Result.tentee { try await documents("reglement_copropriete") }
        async let comptesRendus = Result.tentee { try await documents("pv_ag") }
        async let annexesDocuments = documents(annexes: "document")
        async let annexesRegles = documents(annexes: "regle")
        async let annexesRapports = documents(annexes: "diagnostic")

        let fiche: FicheResidence
        switch try await copropriete {
        case .ok(let ok): fiche = FicheResidence(lue: try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(404, _): return nil
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
        var contenu = ContenuFiche(
            fiche: fiche, batiments: [], regles: [], plans: [], reglements: [], comptesRendus: [],
            diagnostics: [], annexes: [])
        contenu.ranger(await regles, dans: \.regles, de: .regles)
        contenu.ranger(await plans, dans: \.plans, de: .plans)
        contenu.ranger(await reglements, dans: \.reglements, de: .reglement)
        contenu.ranger(await comptesRendus, dans: \.comptesRendus, de: .comptesRendus)
        contenu.ranger(await diagnostics, dans: \.diagnostics, de: .diagnostics)
        if case .ok(let ok) = try? await batiments, let lus = try? ok.body.json {
            contenu.batiments = lus.map(Batiment.init(lu:))
        }
        contenu.annexes =
            ((try? await annexesDocuments) ?? []) + ((try? await annexesRegles) ?? [])
            + ((try? await annexesRapports) ?? [])
        return contenu
    }

    private func reglesDeLaResidence(_ client: Client) async throws -> [RegleResidence] {
        switch try await appeler({ try await client.getReglesResidence() }) {
        // Typée par le contrat 1.5.0 (`RegleResidenceLue`) : lue par son type généré.
        case .ok(let ok):
            return try ok.body.json.map { RegleResidence(id: $0.id, titre: $0.titre, contenu: $0.contenu) }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func typesDeDiagnostics(_ client: Client) async throws -> [TypeDiagnostic] {
        switch try await appeler({ try await client.getDiagnosticsTypes() }) {
        case .ok(let ok): return try ok.body.json.map(TypeDiagnostic.init(lu:))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func rapport(_ id: Int, nom: String, dans installation: Installation) async throws -> URL {
        let client = client(installation.adresse)
        return try await Self.fichierServi(nom: nom, defaut: "rapport-\(id)") {
            let sortie = try await client.getDiagnosticsRapportsRapportIdTélécharger(
                path: .init(rapportId: id))
            if case .undocumented(let statut, _) = sortie { throw ErreurService.depuisLecture(statut) }
        }
    }

    func carnet(perimetre: String?, dans installation: Installation) async throws -> ContenuCarnet {
        let client = client(installation.adresse)
        let sortie = try await appeler {
            try await client.getCarnetEntretien(query: .init(perimetre: perimetre))
        }
        switch sortie {
        // Typée par le contrat 1.5.0 (`CarnetLu`) : lue par son type généré.
        case .ok(let ok): return ContenuCarnet(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func accesReglement(_ installation: Installation) async throws -> Bool {
        let sortie = try await appeler { try await client(installation.adresse).getReglementAcces() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.acces
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func reglement(_ installation: Installation) async throws -> (EtatReglement, [QuestionReglement]) {
        let client = client(installation.adresse)
        async let etat = appeler { try await CorpsServi.garder { try await client.getReglement() } }
        async let questions = appeler { try await client.getReglementQuestions() }
        let servie = try await etat
        let lu: Components.Schemas.EtatReglement
        switch servie.sortie {
        case .ok(let ok): lu = try ok.body.json
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
        let lues: [QuestionReglement]
        switch try await questions {
        case .ok(let ok): lues = try ok.body.json.map(QuestionReglement.init(lue:))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
        return (EtatReglement(lu, corps: servie.corps), lues)
    }

    func poser(_ question: String, dans installation: Installation) async throws -> QuestionReglement {
        let sortie = try await appeler {
            try await client(installation.adresse).postReglementQuestions(
                body: .json(.init(question: question)))
        }
        switch sortie {
        case .created(let cree): return QuestionReglement(lue: try cree.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension EtatReglement {
    /// L'état, du type généré et du corps servi : le service réel et l'API simulée passent par ici.
    init(_ lu: Components.Schemas.EtatReglement, corps: Data?) {
        let relu = Relecture.auDessusDuPlancher(Champs.self, corps: corps)
        self.init(
            disponible: lu.disponible, texteDisponible: lu.texteDisponible, lienReglement: lu.lienReglement,
            avertissementQuestion: relu?.avertissementQuestion?.valeur?.nulSiVide)
    }

    /// Le champ, au-dessus du plancher : facultatif, et illisible il ne fait tomber que lui.
    private struct Champs: Decodable, Sendable {
        let avertissementQuestion: Tolere<String>?
    }
}

extension ContenuCarnet {
    /// Le carnet tel que le contrat le type (`CarnetLu`), ses groupes compris.
    init(_ lu: Components.Schemas.CarnetLu) {
        self.init(
            entrees: lu.entrees.map(EntreeCarnet.init),
            groupes: lu.groupes.map {
                GroupeCarnet(
                    equipement: $0.equipement, libelle: $0.equipementLibelle,
                    entrees: $0.entrees.map(EntreeCarnet.init))
            })
    }
}

extension EntreeCarnet {
    /// Une entrée du carnet telle que le contrat la type (`EntreeCarnetLue`).
    init(_ lue: Components.Schemas.EntreeCarnetLue) {
        self.init(
            date: lue.date, libelle: lue.libelle, origine: lue.origine.brute, detail: lue.detail,
            numero: lue.numero, equipement: lue.equipement, lien: lue.lien, alerte: lue.alerte, extrait: lue.extrait,
            aVenir: lue.aVenir ?? false)
    }
}
