// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// L'Apple TV par le client GÉNÉRÉ (contrat 2.6.0, puis 2.18.0 pour la portée « tv »), sur une
/// session éphémère : la TV n'a ni compte ni cookie. Son jeton part en `Bearer` (`JetonAppareil`)
/// sur le seul client des routes de sa portée — les affiches de l'écran de hall, ou les lectures
/// du compte (`FilDuCompte+API.swift`).
struct ServiceEcranAPI: ServiceEcranTV, LitLesRefus {
    /// La plus grande image qu'une affiche porte : une photo téléversée sur le site.
    private static let plafondImage = 20 * 1024 * 1024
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
        let (sortie, servi) = try await appeler {
            try await CorpsServi.garder { try await client(adresse).postEcransAppairageJeton(body: .json(corps)) }
        }
        switch sortie {
        case .ok(let ok):
            let lu = try ok.body.json
            return .jeton(JetonMasque(lu.jeton), expireLe: lu.expireLe, portee: ChampsJetonEcran.portee(servi))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse):
            // 400 et son `detail` : ce qu'il faut faire ensuite (RFC 8628 §3.5).
            let refus = await Self.refus(statut, reponse)
            if statut == 400, let suite = ReponseAppairage.depuis(detail: refus.phraseDuServeur) { return suite }
            throw refus
        }
    }

    func affiches(_ adresse: URL, jeton: JetonMasque) async throws -> [AfficheHall] {
        switch try await appeler({ try await client(adresse, jeton: jeton).getEcransMoiAffiches() }) {
        case .ok(let ok):
            return try ok.body.json.map {
                AfficheHall(
                    id: $0.id, titre: $0.titre, message: $0.message, images: $0.images.count, creeLe: $0.creeeLe)
            }
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func image(_ affiche: Int, rang: Int, _ adresse: URL, jeton: JetonMasque) async throws -> Data {
        // Le contrat déclare `application/octet-stream`, le serveur sert le type de l'image :
        // le client généré refuse, et son erreur porte le corps — lu sur un 200 seulement.
        do {
            let sortie = try await client(adresse, jeton: jeton).getEcransMoiAffichesAfficheIdImagesRang(
                path: .init(afficheId: affiche, rang: rang))
            switch sortie {
            case .ok(let ok):
                return try await Data(collecting: ok.body.binary, upTo: Self.plafondImage)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        } catch let erreur as ErreurService {
            throw erreur
        } catch {
            if let donnees = try await ClientCoproFirst.fichierServi(error, plafond: Self.plafondImage) {
                return donnees
            }
            throw ErreurService.depuis(ClientCoproFirst.cause(error))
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

/// Ce que la réponse du jeton sert au-dessus du plancher (`JetonEcran.portee`, contrat 2.18.0) —
/// la portée seule, jamais le jeton. Absente ou inconnue : `ecran`, l'écran de hall d'avant.
private struct ChampsJetonEcran: Decodable {
    let portee: String?

    static func portee(_ corps: Data?) -> PorteeAppareil {
        Relecture.auDessusDuPlancher(Self.self, corps: corps)?.portee.flatMap(PorteeAppareil.init(rawValue:)) ?? .ecran
    }
}
