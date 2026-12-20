// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// La proposition de reclassement d'un dossier Bug (#717, coprofirst#3733, contrat 3.17.0) : lue
// seulement pour un dossier Bug, derrière sa porte ; rien ne se montre sur `null` ni sur une
// erreur ; la décision part telle que le contrat la veut.

/// Un serveur qui sert, par « MÉTHODE chemin » (sous `/api`), un statut et un corps — 404
/// ailleurs — et retient chaque requête et son corps.
private final class ServeurReclassement: ClientTransport, @unchecked Sendable {
    let servis: [String: (HTTPResponse.Status, String)]
    private let verrou = NSLock()
    private var recues: [(route: String, corps: Data?)] = []

    init(_ servis: [String: (HTTPResponse.Status, String)]) { self.servis = servis }

    var routes: [String] { verrou.withLock { recues.map(\.route) } }
    func corps(de route: String) -> Data? { verrou.withLock { recues.last { $0.route == route }?.corps } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        let chemin = (request.path ?? "").split(separator: "?").first.map(String.init) ?? ""
        let route = "\(request.method.rawValue) \(chemin.hasPrefix("/api") ? String(chemin.dropFirst(4)) : chemin)"
        let corps = if let body { try await Data(collecting: body, upTo: 1 << 16) } else { Data?.none }
        verrou.withLock { recues.append((route, corps)) }
        guard let (statut, servi) = servis[route] else { return (HTTPResponse(status: .notFound), nil) }
        var reponse = HTTPResponse(status: statut)
        reponse.headerFields[.contentType] = "application/json"
        return (reponse, HTTPBody(servi))
    }
}

/// Une résidence qui sert `contrat` : au plancher, la porte du reclassement est fermée.
private func residence(_ contrat: VersionContrat = .reclassement) -> Installation {
    Installation(
        adresse: URL(string: "https://reclassement.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

/// La proposition telle que `GET /tickets/9/reclassement` la sert (coprofirst v4.6.0).
private let propositionServie = #"""
    {"categorie": "panne", "libelle": "Panne",
     "lecture": {"cle": "cs", "icones": ["shield"], "court": "CS", "long": "Conseil syndical",
      "titre": "Conseil syndical seul", "profils": ["cs"], "perimetre_reserve": false, "hors_perimetre": [],
      "du_perimetre": "", "phrase": "Lue par le conseil syndical seul.", "exclus": "", "par_defaut": false,
      "avertissement": ""}}
    """#

/// Le serveur d'un dossier 9 de `categorie`, qui sert `proposition` à la route du reclassement.
private func serveur(categorie: String = "bug", proposition: (HTTPResponse.Status, String)? = (.ok, propositionServie))
    -> ServeurReclassement {
    var servis: [String: (HTTPResponse.Status, String)] = [
        "GET /tickets/9": (.ok, ticketServi(9).replacingOccurrences(
            of: #""categorie": "panne""#, with: #""categorie": "\#(categorie)""#)),
        "GET /tickets/9/evolutions": (.ok, "[]"), "GET /tickets/9/messages": (.ok, "[]"),
        "POST /tickets/9/reclassement": (.ok, ticketServi(9)),
    ]
    servis["GET /tickets/9/reclassement"] = proposition
    return ServeurReclassement(servis)
}

private func detail(_ serveur: ServeurReclassement, _ installation: Installation = residence()) async throws
    -> DetailAffaire {
    try await ServiceAPI(transport: { _ in serveur }).affaire(9, dans: installation)
}

@Suite struct PropositionReclassementTests {
    @Test func unDossierBugLitLaPropositionServie() async throws {
        let lue = try #require(try await detail(serveur()).reclassement)
        #expect(lue.categorie == "panne")
        #expect(lue.libelle == "Panne")
        #expect(lue.lecture.titre == "Conseil syndical seul")
    }

    @Test func horsDUnDossierBugLaRouteNEstPasAppelee() async throws {
        let serveur = serveur(categorie: "panne")
        #expect(try await detail(serveur).reclassement == nil)
        #expect(!serveur.routes.contains("GET /tickets/9/reclassement"))
    }

    @Test func uneResidenceSousLaPorteNeLaConnaitPas() async throws {
        let serveur = serveur()
        #expect(try await detail(serveur, residence(.plancher)).reclassement == nil)
        #expect(!serveur.routes.contains("GET /tickets/9/reclassement"))
    }

    @Test func sansPropositionLeServeurSertNullEtRienNeSeMontre() async throws {
        let lu = try await detail(serveur(proposition: (.ok, "null")))
        #expect(lu.reclassement == nil)
        #expect(lu.titre == "Essai", "le dossier s'ouvre quand même")
    }

    @Test func uneErreurNeFaitPasTomberLaFiche() async throws {
        #expect(try await detail(serveur(proposition: nil)).reclassement == nil, "404")
        #expect(try await detail(serveur(proposition: (.internalServerError, "{}"))).reclassement == nil)
        #expect(try await detail(serveur(proposition: (.ok, #"{"categorie": 1}"#))).reclassement == nil)
    }
}

@Suite struct DecisionReclassementTests {
    @Test(arguments: [true, false])
    func laDecisionPartTelleQueLeContratLaVeut(accepter: Bool) async throws {
        let serveur = serveur()
        try await ServiceAPI(transport: { _ in serveur })
            .deciderReclassement(accepter: accepter, de: 9, dans: residence())
        let corps = try #require(serveur.corps(de: "POST /tickets/9/reclassement"))
        let envoye = try JSONSerialization.jsonObject(with: corps) as? [String: Bool]
        #expect(envoye == ["accepter": accepter])
    }

    @Test func plusDePropositionLeRefusDuServeurSeDit() async throws {
        let serveur = ServeurReclassement([
            "POST /tickets/9/reclassement": (.notFound, #"{"detail": "Aucune proposition en cours"}"#)
        ])
        await #expect(throws: ErreurService.self) {
            try await ServiceAPI(transport: { _ in serveur })
                .deciderReclassement(accepter: true, de: 9, dans: residence())
        }
    }
}

@Suite struct ReclassementSimuleTests {
    @Test func leDossierBugSimuleSeReclasse() async throws {
        let service = ServiceSimule(delai: .zero)
        let avant = try await service.affaire(47, dans: residence())
        let proposition = try #require(avant.reclassement)
        #expect(avant.categorie == "bug")
        try await service.deciderReclassement(accepter: true, de: 47, dans: residence())
        let apres = try await service.affaire(47, dans: residence())
        #expect(apres.reclassement == nil, "décidée, l'encart s'en va")
        #expect(apres.categorie == proposition.categorie)
        #expect(apres.lecture == proposition.lecture)
        await #expect(throws: ErreurService.self, "un second envoi : plus de proposition") {
            try await service.deciderReclassement(accepter: true, de: 47, dans: residence())
        }
    }

    @Test func gardePriveLeDossierSimuleSeClot() async throws {
        let service = ServiceSimule(delai: .zero)
        try await service.deciderReclassement(accepter: false, de: 47, dans: residence())
        let apres = try await service.affaire(47, dans: residence())
        #expect(apres.close)
        #expect(apres.categorie == "bug")
        #expect(apres.reclassement == nil)
    }

    @Test func derriereSaPorteCommeLeServiceReel() async throws {
        let service = ServiceSimule(delai: .zero)
        #expect(try await service.affaire(47, dans: residence(.plancher)).reclassement == nil)
        #expect(try await service.affaire(41, dans: residence()).reclassement == nil, "pas un dossier Bug")
    }
}

@Suite struct TextesReclassementTests {
    @Test func quiLiraSeLitEnGras() throws {
        let phrase = TextesReclassement.luPar("Conseil syndical seul")
        #expect(String(phrase.characters) == "Reclassé, il sera lu par : Conseil syndical seul.")
        let gras = try #require(phrase.range(of: "Conseil syndical seul"))
        #expect(phrase[gras].inlinePresentationIntent == .stronglyEmphasized)
        #expect(phrase.runs.count == 3, "la phrase, le nom en gras, le point")
    }

    @Test func lAnglaisEstCeluiDuSite() {
        let anglais = Langue.en
        #expect(
            TextesReclassement.reclasserEn("Fault", dans: anglais) == "Reclassify as “Fault”")
        #expect(
            String(TextesReclassement.luPar("CS", dans: anglais).characters)
                == "Once reclassified, it will be read by: CS.")
        #expect(TextesReclassement.confirmer(.garder, dans: anglais) == "Keep private")
    }

    @Test func chaqueDecisionDitSonGeste() {
        let proposition = PropositionReclassement(
            categorie: "panne", libelle: "Panne",
            lecture: Lecture(
                cle: "cs", icones: [], court: "CS", titre: "Conseil syndical seul", perimetreReserve: false,
                phrase: "", exclus: "", parDefaut: false))
        #expect(DecisionReclassement.reclasser.accepter)
        #expect(!DecisionReclassement.garder.accepter)
        #expect(TextesReclassement.message(.reclasser, proposition).contains("« Panne »"))
        #expect(TextesReclassement.message(.reclasser, proposition).hasSuffix(": Conseil syndical seul."))
        #expect(TextesReclassement.titre(.garder) == "Garder ce dossier privé")
    }
}
