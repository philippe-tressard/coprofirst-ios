// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import OpenAPIRuntime

/// `Accept-Language` : la langue APPLIQUÉE, posée sur chaque requête (#546). Le serveur répond
/// dans le choix du compte, sinon dans cette langue (`utils/langue.langue_des_reponses`, lot 6
/// de coprofirst#3301) : un compte « Automatique » reçoit ses refus dans la langue que l'app
/// affiche. L'URLSession pose l'en-tête d'elle-même, d'après l'appareil et les langues de
/// l'app, pas d'après le choix du compte : l'app ne s'y fie pas — comme l'Android (#480).
/// La plus intérieure des portes : une requête rejouée (renouvellement, #81) la porte aussi.
struct PoserLaLangue: ClientMiddleware {
    var langue: @Sendable () -> Langue = { Langue.courante }

    func intercept(
        _ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
        next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        var request = request
        request.headerFields[.acceptLanguage] = langue().enTete
        return try await next(request, body, baseURL)
    }
}
