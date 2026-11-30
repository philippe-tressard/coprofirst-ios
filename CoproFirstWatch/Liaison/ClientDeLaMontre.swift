// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Le client de la montre : le jeton de la liaison en porteur (`JetonAppareil`, #342), vers
/// l'adresse de la liaison seulement, sur une session éphémère sans cookie — un cookie présent
/// l'emporterait côté serveur. Le même pour la cloche (`ClocheParJeton`) et la mesure
/// (`ServiceAudienceDeLaMontre`, #456).
enum ClientDeLaMontre {
    /// `transport` : celui d'un test ; `nil`, la session éphémère.
    static func client(_ liaison: LiaisonGardee, transport: (any ClientTransport)? = nil) -> Client {
        let porteur = [JetonAppareil(liaison.jeton)]
        if let transport {
            return ClientCoproFirst.client(installation: liaison.adresse, transport: transport, middlewares: porteur)
        }
        return ClientCoproFirst.client(
            installation: liaison.adresse, session: URLSession(configuration: .ephemeral), middlewares: porteur)
    }
}
