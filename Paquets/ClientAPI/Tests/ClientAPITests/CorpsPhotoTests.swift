// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import ClientAPI

/// Ce qui part vraiment (#893) : le premier envoi en plusieurs parties de l'app.
private final class TransportDuCorps: ClientTransport, @unchecked Sendable {
    private(set) var type = ""
    private(set) var corps = Data()

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        type = request.headerFields[.contentType] ?? ""
        if let body { corps = try await Data(collecting: body, upTo: 1_000_000) }
        var reponse = HTTPResponse(status: .ok)
        reponse.headerFields[.contentType] = "application/json"
        return (reponse, HTTPBody(#"{"url":"/uploads/avatars/x.jpg"}"#))
    }
}

private final class TransportDuRetrait: ClientTransport, @unchecked Sendable {
    private(set) var demande = ""

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        demande = "\(request.method.rawValue) \(baseURL.path)\(request.path ?? "")"
        return (HTTPResponse(status: .noContent), nil)
    }
}

/// La méthode greffée au-dessus du plancher (#893) part bien, et son 204 se lit.
@Test func leRetraitDeLaPhotoPartEnDelete() async throws {
    let transport = TransportDuRetrait()
    let client = ClientCoproFirst.client(
        installation: URL(string: "https://demo.coprofirst.fr")!, transport: transport)

    _ = try await client.deleteUploadsAvatar().noContent

    #expect(transport.demande == "DELETE /api/uploads/avatar")
}

@Test func laPhotoPartEnUnePartieNommeeSansNomPersonnel() async throws {
    let transport = TransportDuCorps()
    let client = ClientCoproFirst.client(
        installation: URL(string: "https://demo.coprofirst.fr")!, transport: transport)

    _ = try await client.postUploadsAvatar(body: CorpsPhoto.avatar(jpeg: Data("octets".utf8))).ok

    #expect(transport.type.hasPrefix("multipart/form-data; boundary="))
    let envoye = try #require(String(bytes: transport.corps, encoding: .utf8))
    #expect(envoye.contains(#"name="file""#))
    #expect(envoye.contains(#"filename="photo.jpg""#))
    #expect(envoye.contains("octets"))
}
