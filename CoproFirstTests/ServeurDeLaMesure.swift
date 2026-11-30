// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime

/// Un serveur qui reçoit la mesure d'audience et garde chaque requête telle qu'elle est partie —
/// la route, le porteur, le corps —, puis répond `statut` (204 par défaut). Les trois cibles le
/// compilent (iPhone, Apple TV, montre : `project.yml`) : le lot se juge sur la requête RÉELLE.
final class ServeurDeLaMesure: ClientTransport, @unchecked Sendable {
    struct Recue: Sendable {
        let operation: String
        /// La route, sous l'adresse de base (`/telemetry/collect`).
        let chemin: String
        /// L'adresse de base du client : `https://<hôte>/api/`.
        let base: String
        let autorisation: String?
        let corps: Data?

        /// Le corps lu en JSON : `canal`, `appareil`, `events`.
        var lot: [String: Any]? {
            corps.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        }
        var pages: [String] { (lot?["events"] as? [[String: String]])?.compactMap { $0["page"] } ?? [] }
    }

    private let verrou = NSLock()
    private var lues: [Recue] = []
    private let statut: HTTPResponse.Status

    init(statut: HTTPResponse.Status = .noContent) { self.statut = statut }

    var recues: [Recue] { verrou.withLock { lues } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        var corps: Data?
        if let body { corps = try await Data(collecting: body, upTo: 16_384) }
        let recue = Recue(
            operation: operationID, chemin: request.path ?? "", base: baseURL.absoluteString,
            autorisation: request.headerFields[.authorization], corps: corps)
        verrou.withLock { lues.append(recue) }
        return (HTTPResponse(status: statut), nil)
    }

    /// Attend qu'une requête arrive : un état, jamais une durée fixe.
    func attendre(_ nombre: Int = 1) async -> Bool {
        for _ in 0..<400 where recues.count < nombre { try? await Task.sleep(for: .milliseconds(5)) }
        return recues.count >= nombre
    }
}
