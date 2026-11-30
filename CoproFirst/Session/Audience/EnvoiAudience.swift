// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Le lot de la mesure d'audience par le client GÉNÉRÉ, écrit UNE fois pour les trois cibles
/// (#456) : chacune n'apporte que son client — la session de l'iPhone, ou le jeton de la TV
/// et de la montre (`JetonAppareil`).
///
/// Le lot est typé (`LotAudience`), canal et appareil compris. `ios` range ses vues sous
/// « App Apple » ; une valeur hors de la liste du serveur serait refusée (422) — elle ne
/// s'écrit pas, elle se choisit dans l'énumération générée (`.ios`, `AppareilAudience`).
enum EnvoiAudience {
    /// L'action d'une page vue — celle du site (`trackPageView`).
    static let action = "view"

    static func poster(_ pages: [String], appareil: AppareilAudience, par client: Client) async throws {
        let lot = Components.Schemas.LotAudience(
            appareil: appareil.rawValue, canal: .ios, events: pages.map { .init(action: action, page: $0) })
        switch try await client.postTelemetryCollect(body: .json(lot)) {
        case .noContent: return
        case .unprocessableContent: throw RefusDeLaMesure(statut: 422)
        case .undocumented(let statut, _): throw RefusDeLaMesure(statut: statut)
        }
    }
}

/// Le lot n'a pas été reçu (422, 401, 403…) : la file le tait (`MesureAudience`). Sa propre
/// erreur, jamais celle d'une lecture : un refus de la mesure ne désappaire ni la TV ni la
/// montre, et ne ferme pas la session de l'iPhone.
struct RefusDeLaMesure: Error, Equatable {
    let statut: Int
}
