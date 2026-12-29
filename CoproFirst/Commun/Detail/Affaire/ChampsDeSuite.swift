// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce qu'une Suite envoie au-dessus du plancher, en UN seul ajout : deux `CorpsEnvoye.completer`
/// imbriqués se remplaceraient. Le stand-by (#879), la date de fin (#881), et un état servi à proposer
/// (`a_proposer`) que le type généré ne connaît pas encore — « À confirmer » —, posé là où le corps généré
/// le tait. Le jour où le plancher le déclare, il repart de lui-même par le type généré.
struct ChampsDeSuite: Hashable, Encodable, Sendable {
    let nouveauStatut: String?
    let standBy: Bool?
    let standByReprise: String?
    let dateFin: String?

    /// `etat` : le nouvel état, `nil` quand l'entrée n'en donne pas.
    init(etat: String?, pause: PauseEnvoyee? = nil, dateFin: String? = nil) {
        nouveauStatut = etat.flatMap { Components.Schemas.StatutTicket(rawValue: $0) == nil ? $0 : nil }
        standBy = pause?.standBy
        standByReprise = pause?.standByReprise
        self.dateFin = dateFin
    }

    private var vide: Bool { nouveauStatut == nil && standBy == nil && dateFin == nil }

    /// L'appel généré, avec ces champs dans son corps ; tel quel quand il n'y a rien à ajouter.
    func joints<T: Sendable>(_ appel: () async throws -> T) async throws -> T {
        vide ? try await appel() : try await CorpsEnvoye.completer(avec: self, appel)
    }
}
