// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce qui ouvre le compte simulé sans mot de passe (#868) : une passkey et un compte lié de même
/// numéro, à la forme des deux routes. Tout est inventé.
enum FixturesMoyens {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /auth/passkeys → `[PasskeyLue]`.
    static let passkeys = #"""
        [{"id": 3, "nom": "Téléphone d'essai", "cree_le": "2026-11-02T09:00:00Z",
          "utilisee_le": "2026-12-20T17:30:00Z"}]
        """#

    /// GET /auth/identites → `[IdentiteLue]`.
    static let identites = #"""
        [{"id": 3, "fournisseur": "google", "nom": "Google", "cree_le": "2026-11-02T09:00:00Z", "utilisee_le": null}]
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "passkeys", schema: "PasskeyLue", json: passkeys),
        Reponse(nom: "identites", schema: "IdentiteLue", json: identites),
    ]

    /// Les deux listes relues par les types GÉNÉRÉS, comme le service réel.
    static func lus() throws -> [MoyenDEntree] {
        try Relecture.generee([Components.Schemas.PasskeyLue].self, json: passkeys).map(MoyenDEntree.init)
            + Relecture.generee([Components.Schemas.IdentiteLue].self, json: identites).map(MoyenDEntree.init)
    }
}
#endif
