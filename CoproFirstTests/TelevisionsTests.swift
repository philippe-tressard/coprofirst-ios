// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// Profil › Mes TV (#443, serveur coprofirst#3182) : la confirmation du code par TOUT profil, la
// liste, le retrait, la phrase du serveur, la porte de version — et la déconnexion, qui ne
// retire pas la TV.

private let installation = Installation(
    adresse: URL(string: "https://residence.example.com")!, nom: "Les Tilleuls", aUnLogo: false, codePalette: nil,
    versionContrat: VersionContrat.plancher.description)

@Test func lesDeuxServicesRealisentMesTV() {
    let _: any ServiceTelevisions = ServiceAPI()
    let _: any ServiceTelevisions = ServiceSimule(delai: .zero)
}

/// Au plancher (v3.133.14, #473) : Mes TV s'offrent à toute installation qui dit son contrat ; un
/// contrat absent ou illisible ne les offre pas — l'entrée du Profil ne s'y offre pas.
@Test func mesTVNeSOffrentQuAUneInstallationQuiDitSonContrat() {
    #expect(VersionContrat.plancher >= VersionContrat(2, 18, 0), "la TV du compte est au plancher")
    #expect(installation.sert(.plancher))
    var ancienne = installation
    ancienne.versionContrat = nil
    #expect(!ancienne.sert(.plancher), "un contrat absent ferme l'entrée")
    ancienne.versionContrat = "2.x"
    #expect(!ancienne.sert(.plancher), "un contrat illisible aussi")
}

/// La saisie suit la règle du site : huit lettres (tiret, espaces et casse libres) et un nom.
@Test func laSaisieDemandeHuitLettresEtUnNom() {
    #expect(!SaisieTelevision(code: "bcdf-ghjk").complete, "un nom manque")
    #expect(SaisieTelevision(code: "bcdf-ghjk", nom: " Salon ").complete)
    #expect(SaisieTelevision(code: "bcdf ghjk", nom: "Salon").lettres == "BCDFGHJK")
    #expect(!SaisieTelevision(code: "BCDF-GHJ", nom: "Salon").complete, "sept lettres")
    #expect(SaisieTelevision(nom: "  Salon ").nomSaisi == "Salon")
}

/// Un locataire appaire seul sa TV : elle entre en tête de la liste ; il la retire.
@Test func unLocataireAppaireVoitEtRetireSaTV() async throws {
    let service = ServiceSimule(delai: .zero)
    service.profilSimule.statut = "locataire"
    service.profilSimule.roles = []
    let avant = try await service.televisions(dans: installation)
    #expect(avant.map(\.nom) == ["Chambre", "Salon"])
    let nom = try await service.appairerTelevision(
        SaisieTelevision(code: FixturesTelevisions.codeAffiche.lowercased(), nom: " Bureau "), dans: installation)
    #expect(nom == "Bureau")
    let apres = try await service.televisions(dans: installation)
    #expect(apres.first?.nom == "Bureau" && apres.first?.vuLe == nil)
    try await service.retirerTelevision(try #require(apres.first).id, dans: installation)
    #expect(try await service.televisions(dans: installation) == avant)
}

/// Un code inconnu, une neuvième TV : la phrase du serveur, telle quelle.
@Test func unRefusRendLaPhraseDuServeur() async throws {
    let service = ServiceSimule(delai: .zero)
    await #expect(throws: ErreurService.refus(.init(phrase: FixturesTelevisions.codeInconnu))) {
        _ = try await service.appairerTelevision(SaisieTelevision(code: "ZZZZ-ZZZZ", nom: "Salon"), dans: installation)
    }
    for numero in 0..<(FixturesTelevisions.parCompte - 2) {
        _ = try await service.appairerTelevision(
            SaisieTelevision(code: FixturesTelevisions.codeAffiche, nom: "TV \(numero)"), dans: installation)
    }
    await #expect(throws: ErreurService.refus(.init(phrase: FixturesTelevisions.tropDeTelevisions))) {
        _ = try await service.appairerTelevision(
            SaisieTelevision(code: FixturesTelevisions.codeAffiche, nom: "Une de trop"), dans: installation)
    }
}

/// Le service réel : `POST /televisions` porte le code normalisé et le nom ; un 404 du serveur
/// rend SA phrase ; la liste se lit par le type généré.
@Test func leServiceReelEnvoieLeCodeEtLitLaPhraseDuServeur() async throws {
    let serveur = ServeurDesTV()
    let service = ServiceAPI(transport: { _ in serveur })
    let saisie = SaisieTelevision(code: "bcdf-ghjk", nom: " Salon ")
    let nom = try await service.appairerTelevision(saisie, dans: installation)
    #expect(nom == "Salon")
    let envoye = try #require(serveur.corps.first)
    let lu = try #require(JSONSerialization.jsonObject(with: envoye) as? [String: String])
    #expect(lu == ["code_court": "BCDFGHJK", "nom": "Salon"])

    serveur.refuser = true
    await #expect(throws: ErreurService.refus(.init(phrase: FixturesTelevisions.codeInconnu))) {
        _ = try await service.appairerTelevision(SaisieTelevision(code: "zzzz-zzzz", nom: "Salon"), dans: installation)
    }
    serveur.refuser = false
    #expect(try await service.televisions(dans: installation) == FixturesTelevisions.televisionsLues())
    try await service.retirerTelevision(3, dans: installation)
    #expect(serveur.chemins.contains("DELETE /api/televisions/3"))
}

/// 🔴 Se déconnecter de l'iPhone NE RETIRE PAS la TV (29/11/2026) : la sortie ne touche à aucune
/// route des TV — l'inverse de la montre.
@Test func seDeconnecterNeRetirePasLaTV() async {
    let serveur = ServeurDesTV()
    let service = ServiceAPI(transport: { _ in serveur })
    _ = await service.deconnecter(installation)
    #expect(serveur.chemins.contains("POST /api/auth/logout"))
    #expect(!serveur.chemins.contains { $0.contains("/televisions") })
}

/// Un serveur des TV : il enregistre chaque requête et le corps envoyé. Aucun réseau.
private final class ServeurDesTV: ClientTransport, @unchecked Sendable {
    private let verrou = NSLock()
    private var lus: [String] = []
    private var envoyes: [Data] = []
    var refuser = false

    var chemins: [String] { verrou.withLock { lus } }
    var corps: [Data] { verrou.withLock { envoyes } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        let chemin = baseURL.path() + (request.path ?? "")
        var envoye: Data?
        if let body { envoye = try await Data(collecting: body, upTo: 1024) }
        verrou.withLock {
            lus.append("\(request.method.rawValue) \(chemin.replacingOccurrences(of: "//", with: "/"))")
            if let envoye { envoyes.append(envoye) }
        }
        var reponse = HTTPResponse(status: .ok)
        reponse.headerFields[.contentType] = "application/json"
        switch request.method {
        case .post where refuser:
            reponse.status = .notFound
            return (reponse, HTTPBody(#"{"detail": "\#(FixturesTelevisions.codeInconnu)"}"#))
        case .post where chemin.hasSuffix("/televisions"):
            reponse.status = .created
            return (reponse, HTTPBody(#"{"nom": "Salon"}"#))
        case .post: return (reponse, HTTPBody("{}"))
        case .delete: return (HTTPResponse(status: .noContent), nil)
        default: return (reponse, HTTPBody(FixturesTelevisions.televisions))
        }
    }
}
