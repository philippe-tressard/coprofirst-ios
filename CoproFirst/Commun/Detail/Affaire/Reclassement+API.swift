// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La proposition de reclassement d'un dossier Bug par le client généré (#717) : les deux
/// routes de `/tickets/{id}/reclassement` (contrat 3.17.0, au-dessus du plancher).
extension ServiceAPI {
    /// GET /tickets/{id}/reclassement : la proposition servie à l'auteur, ou `nil`.
    ///
    /// Seulement pour un dossier Bug, et derrière sa porte : une résidence plus ancienne ne
    /// connaît pas la route. Rien ne se dit sur un échec — ni l'erreur, ni l'absence (le
    /// serveur sert `null` : sans proposition, il n'y a rien à montrer), ni hors ligne : la
    /// fiche s'ouvre sans l'encart, comme le site.
    func propositionReclassement(de affaire: DetailAffaire, dans installation: Installation) async
        -> PropositionReclassement? {
        guard affaire.categorie == PropositionReclassement.categorieBug, installation.sert(.reclassement) else {
            return nil
        }
        let sortie = try? await appeler {
            try await client(installation.adresse).getTicketsTicketIdReclassement(path: .init(ticketId: affaire.id))
        }
        guard case .ok(let ok) = sortie, let servie = try? ok.body.json else { return nil }
        return PropositionReclassement(servie)
    }

    /// POST /tickets/{id}/reclassement : la décision de l'auteur. Le dossier rendu n'est pas
    /// relu ici : la fiche se relit entière (le dossier, son fil, et l'encart qui s'en va).
    /// 404 : plus de proposition (déjà décidée, ou le dossier a changé) — la phrase du serveur.
    func deciderReclassement(accepter: Bool, de affaire: Int, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postTicketsTicketIdReclassement(
                path: .init(ticketId: affaire), body: .json(.init(accepter: accepter)))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}
