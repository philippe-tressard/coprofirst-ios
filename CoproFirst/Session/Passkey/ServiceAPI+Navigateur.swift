// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La connexion par le navigateur (#804) : la page de l'installation vérifie la passkey et rend
/// un code de 60 secondes ; l'app l'échange, avec son secret, contre SA session.
///
/// Une demande par appel, oubliée quand il finit. L'échange part UNE fois : ni renouvellement
/// (`RenouvelerSurRefus.horsRenouvellement`), ni nouvel essai — un code présenté deux fois ferme
/// la session qu'il a ouverte. La réponse perdue, la personne recommence.
extension ServiceAPI {
    func connecterParLeNavigateur(_ hote: HoteConfirme) async throws -> CompteEntre {
        let installation = hote.installation
        guard voieDeLaPasskey(installation) == .navigateur else { throw ErreurPasskey.impossible }
        let demande = DemandeDeConnexion(installation.adresse)
        let code = try demande.code(dans: await navigateur.ouvrir(demande.adresse))
        let sortie = try await appeler {
            try await client(installation.adresse).postAuthAppSession(
                body: .json(.init(code: code.enClair, codeVerifier: demande.verificateur.enClair)))
        }
        switch sortie {
        case .ok(let ok):
            // La session vit en mémoire, comme après le mot de passe (`connecter`).
            return CompteEntre(email: try ok.body.json.email)
        case .unprocessableContent:
            throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse):
            // 401 : « Cette connexion a expiré. Recommencez depuis l’app. », la phrase du serveur.
            throw await Self.refusALEntree(statut, reponse)
        }
    }
}
