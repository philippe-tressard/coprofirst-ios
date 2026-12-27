// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

/// « À propos » : la mention du pied de page du site et ses textes légaux.
struct AProposTests {
    @Test func laMentionDeLAnneeEstCelleDuSite() {
        #expect(AProposResidence.mentionAnnee(debut: nil, courante: 2026) == "© 2026")
        #expect(AProposResidence.mentionAnnee(debut: 2026, courante: 2026) == "© 2026")
        #expect(AProposResidence.mentionAnnee(debut: 2024, courante: 2026) == "© 2024–2026")
    }

    @Test func lesClesServiesSontLuesEtUnTexteVideSeTait() {
        let lu = AProposResidence(
            config: [TextesDuPied.cleAnneeDebut: " 2025 ", TextesDuPied.cleTexte: "  "],
            mentions: TexteLegal(francais: "<p>Éditeur</p>"), confidentialite: TexteLegal(francais: ""))
        #expect(lu.anneeDebut == 2025 && lu.texte == nil)
        #expect(lu.mentionsLegales?.html == "<p>Éditeur</p>" && lu.confidentialite == nil)
    }

    @Test func leTexteSeLitDansLaLangueDeLInterfaceAvecLAvisServi() async throws {
        let porte = PorteLegale(parLangue: .ok)
        let lu = try #require(try await porte.lire(.confidentialite, langue: "en"))
        #expect(lu.langue == "en" && lu.html == "<p>Data</p>")
        #expect(lu.avis == "Courtesy translation." && lu.lienQuiFaitFoi == "Read the French version")
        #expect(lu.faitFoi == "fr")
        #expect(porte.chemins == ["/api/config/legal/politique_confidentialite?langue=en"])
    }

    @Test func uneInstallationSansPageParLangueDonneLAncienTexte() async throws {
        let porte = PorteLegale(parLangue: .notFound)
        let lu = try #require(try await porte.lire(.mentions, langue: "en"))
        #expect(lu.html == "<p>Éditeur</p>" && lu.langue == "fr")
        #expect(lu.avis == nil && lu.lienQuiFaitFoi == nil)
        #expect(porte.chemins == ["/api/config/legal/mentions_legales?langue=en", "/api/config/legal"])
    }

    @Test func unAutreRefusNeSeRepliePas() async {
        let porte = PorteLegale(parLangue: .internalServerError)
        await #expect(throws: ErreurService.self) { try await porte.lire(.mentions, langue: "en") }
        #expect(porte.chemins.count == 1)
    }

    @Test func lesDeuxServicesSaventLire() {
        // À la compilation : `Parcours.serviceAPropos` force la conversion.
        let _: any ServiceAPropos = ServiceSimule()
        let _: any ServiceAPropos = ServiceAPI()
    }
}

/// Les deux routes légales d'une installation factice : la page par langue répond `parLangue`,
/// l'ancienne toujours.
private final class PorteLegale: ClientTransport, @unchecked Sendable {
    private let parLangue: HTTPResponse.Status
    private let verrou = NSLock()
    private var demandes: [String] = []

    init(parLangue: HTTPResponse.Status) {
        self.parLangue = parLangue
    }

    var chemins: [String] { verrou.withLock { demandes } }

    func lire(_ cle: CleLegale, langue: String) async throws -> TexteLegal? {
        let service = ServiceAPI(transport: { _ in self })
        let adresse = URL(string: "https://demo.test")!
        let installation = try #require(Installation(adresse: adresse, config: ["site_nom": "Les Tilleuls"]))
        return try await service.texteLegal(cle, langue: langue, dans: installation)
    }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        let chemin = baseURL.path + (request.path ?? "")
        verrou.withLock { demandes.append(chemin) }
        let ancienne = !chemin.contains("/config/legal/")
        let statut = ancienne ? .ok : parLangue
        let json =
            ancienne
            ? #"{"mentions_legales": "<p>Éditeur</p>"}"#
            : #"""
            {"cle": "politique_confidentialite", "langue": "en", "langue_interface": "en", "fait_foi": "fr",
             "avis": "Courtesy translation.", "lien_version_qui_fait_foi": "Read the French version",
             "html": "<p>Data</p>"}
            """#
        var reponse = HTTPResponse(status: statut)
        reponse.headerFields[.contentType] = "application/json"
        return (reponse, HTTPBody(statut == .ok ? json : "{}"))
    }
}
