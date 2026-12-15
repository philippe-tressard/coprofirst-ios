// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// GET /masquages, tel que le serveur le sert au compte simulé : une personne masquée.
/// `scripts/verifier-fixtures.py` le juge contre le schéma du serveur. Tout est inventé.
enum FixturesMasquages {
    typealias Reponse = FixturesAcces.Reponse

    static let masquages = #"""
        [
          {"auteur_id": 31, "auteur": "Dominique EXEMPLE", "cree_le": "2026-11-12T18:30:00Z"}
        ]
        """#

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [Reponse(nom: "masquages", schema: "MasquageRead", json: masquages)]

    static func lus() throws -> [Masquage] {
        try Relecture.generee([Components.Schemas.MasquageRead].self, json: masquages).map(Masquage.init)
    }
}
#endif
