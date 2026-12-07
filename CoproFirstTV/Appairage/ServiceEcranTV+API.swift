// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// L'Apple TV par le client GÉNÉRÉ (la portée « tv » au plancher depuis #473, seule depuis
/// #464), sur une session éphémère : la TV n'a ni compte ni cookie. Son jeton part en `Bearer`
/// (`JetonAppareil`) sur le seul client des routes de sa portée, les lectures du compte
/// (`FilDuCompte+API.swift`).
struct ServiceEcranAPI: ServiceEcranTV, LitLesRefus {
    /// Le transport d'un test (un serveur simulé qui enregistre) ; `nil` : une session éphémère.
    let transport: (any ClientTransport)?

    init(transport: (any ClientTransport)? = nil) { self.transport = transport }

    /// Le transport des requêtes écrites hors du client généré (une photo de `/uploads/…`).
    var transportOuSession: any ClientTransport {
        transport ?? ClientCoproFirst.transport(session: URLSession(configuration: .ephemeral))
    }

    func client(_ adresse: URL, jeton: JetonMasque? = nil) -> Client {
        ClientCoproFirst.client(
            installation: adresse, transport: transportOuSession, middlewares: jeton.map { [JetonAppareil($0)] } ?? [])
    }

    func demander(_ adresse: URL) async throws -> DemandeAppairageTV {
        switch try await appeler({ try await client(adresse).postEcransAppairage() }) {
        case .ok(let ok):
            let lu = try ok.body.json
            return DemandeAppairageTV(
                codeAppareil: lu.codeAppareil, codeCourt: lu.codeCourt, expireDans: lu.expireDans,
                intervalle: lu.intervalle)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func interroger(_ codeAppareil: String, _ adresse: URL) async throws -> ReponseAppairage {
        let corps = Components.Schemas.Interrogation(codeAppareil: codeAppareil)
        switch try await appeler({ try await client(adresse).postEcransAppairageJeton(body: .json(corps)) }) {
        case .ok(let ok):
            // `portee` se décode par le type généré, qui ne connaît que « tv » (contrat 3.0.0) : un
            // jeton d'une autre portée ne se lit pas, et la TV ne le garde pas.
            let lu = try ok.body.json
            return .jeton(JetonMasque(lu.jeton), expireLe: lu.expireLe)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse):
            // 400 et son `detail` : ce qu'il faut faire ensuite (RFC 8628 §3.5).
            let refus = await Self.refus(statut, reponse)
            if statut == 400, let suite = ReponseAppairage.depuis(detail: refus.phraseDuServeur) { return suite }
            throw refus
        }
    }

    /// L'appel généré ; une erreur de transport devient la phrase de l'iPhone.
    func appeler<T>(_ appel: () async throws -> T) async throws -> T { try await Self.appeler(appel) }

    static func appeler<T>(_ appel: () async throws -> T) async throws -> T {
        do { return try await appel() } catch let erreur as ErreurService {
            throw erreur
        } catch { throw ErreurService.depuis(ClientCoproFirst.cause(error)) }
    }
}
