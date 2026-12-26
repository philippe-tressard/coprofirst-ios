// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// La connexion par passkey, par le client GÉNÉRÉ — les deux routes publiques du site.
///
/// Elle ne passe pas par `GardeHote` : aucun secret ne part. La réponse signée ne vaut que
/// pour le domaine de la passkey, que `DefiDeConnexion.lu` exige égal à l'hôte appelé, et
/// iOS ne la signe que pour un domaine associé à l'app (`PasskeysDeLApp.domaines`).
extension ServiceAPI {
    func voieDeLaPasskey(_ installation: Installation) -> VoiePasskey { PasskeysDeLApp.voie(installation) }

    func connecterParPasskey(_ installation: Installation) async throws -> String? {
        guard voieDeLaPasskey(installation) == .native else { throw ErreurPasskey.impossible }
        let client = client(installation.adresse)
        let options: OpenAPIObjectContainer
        switch try await appeler({ try await client.postAuthPasskeysConnexionDefi() }) {
        case .ok(let ok): options = try ok.body.json.additionalProperties
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
        let defi = try DefiDeConnexion.lu(json: JSONEncoder().encode(options), pour: installation.hote)
        let signee = try await presentateur.presenter(defi)
        let reponse = try JSONDecoder().decode(OpenAPIObjectContainer.self, from: signee.json())
        let sortie = try await appeler {
            try await client.postAuthPasskeysConnexion(
                body: .json(.init(reponse: .init(additionalProperties: reponse))))
        }
        switch sortie {
        case .ok(let ok):
            // La session vit en mémoire, comme après le mot de passe (`connecter`).
            return try ok.body.json.email
        case .unprocessableContent:
            throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse):
            // 401 : « Passkey non reconnue. », la phrase du serveur — pas une session expirée.
            throw await Self.refusALEntree(statut, reponse)
        }
    }
}
