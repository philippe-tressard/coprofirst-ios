// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Où l'app peut présenter une passkey : une installation qui sert la connexion par passkey
/// (`VersionContrat.passkeys`), à un domaine que les droits de l'app déclarent.
enum PasskeysDeLApp {
    /// Les domaines `webcredentials:` des droits (`project.yml`) — la même liste, que
    /// `PasskeyTests` confronte au fichier. Un domaine s'inscrit AU BUILD : une installation à
    /// un autre domaine n'a pas de passkey dans l'app (sa suite : coprofirst#3905). La démo
    /// n'y est pas : le serveur y suspend les passkeys (`passkey_admin.passkeys_offertes`).
    static let domaines: Set<String> = ["5hostachy.fr"]

    static func offertes(_ installation: Installation) -> Bool {
        installation.sert(.passkeys) && domaines.contains(installation.hote.lowercased())
    }
}

/// La connexion par passkey, par le client GÉNÉRÉ — les deux routes publiques du site.
///
/// Elle ne passe pas par `GardeHote` : aucun secret ne part. La réponse signée ne vaut que
/// pour le domaine de la passkey, que `DefiDeConnexion.lu` exige égal à l'hôte appelé, et
/// iOS ne la signe que pour un domaine associé à l'app (`PasskeysDeLApp.domaines`).
extension ServiceAPI {
    func passkeysOffertes(_ installation: Installation) -> Bool {
        PasskeysDeLApp.offertes(installation)
    }

    func connecterParPasskey(_ installation: Installation) async throws -> String? {
        guard PasskeysDeLApp.offertes(installation) else { throw ErreurPasskey.impossible }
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
