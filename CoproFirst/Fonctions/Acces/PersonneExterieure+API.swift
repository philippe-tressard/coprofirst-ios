// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Confier un accès du lot à une personne extérieure, ou le reprendre, par le client généré
/// (#720, coprofirst#3777) : les deux routes de `/acces/{type_cle}/{objet_id}/personne-exterieure`
/// (contrat 3.18.0, au-dessus du plancher). L'écran ne les offre que derrière leur porte et
/// sur `peut_confier` servi (`AccesDetenu.confiable`) ; le serveur reste le seul juge, et un
/// refus (403, 404, 422 : badge perdu, chez le locataire, courriel invalide) se dit avec sa phrase.
extension ServiceAPI {
    func confier(_ acces: AccesDetenu, a saisie: SaisiePersonneExterieure, dans installation: Installation)
        async throws {
        let envoyee = saisie.envoyee
        let corps = Components.Schemas.PersonneExterieureBody(
            courriel: envoyee.courriel, fonction: envoyee.fonction, nom: envoyee.nom, telephone: envoyee.telephone)
        let sortie = try await appeler {
            try await client(installation.adresse).putAccesTypeCleObjetIdPersonneExterieure(
                path: .init(objetId: acces.id, typeCle: acces.type), body: .json(corps))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func reprendre(_ acces: AccesDetenu, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteAccesTypeCleObjetIdPersonneExterieure(
                path: .init(objetId: acces.id, typeCle: acces.type))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}
