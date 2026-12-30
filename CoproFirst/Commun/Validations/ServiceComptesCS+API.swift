// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// « Comptes & accès » par le client GÉNÉRÉ : chaque réponse se lit par son type
/// (contrat 1.12.0, coprofirst#2522).
extension ServiceAPI: ServiceComptesCS {
    func comptesEnAttente(_ installation: Installation) async throws -> [CompteEnAttente] {
        let sortie = try await appeler { try await client(installation.adresse).getAdminComptesEnAttente() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(CompteEnAttente.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func commandesEnAttente(_ installation: Installation) async throws -> [CommandeEnAttente] {
        let sortie = try await appeler { try await client(installation.adresse).getAdminCommandesAcces() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(CommandeEnAttente.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func traiterCompte(
        _ id: Int, valider: Bool, lotsDuNom: [Int]?, dans installation: Installation
    ) async throws -> PhraseAvis? {
        let corps = Components.Schemas.CompteAction(action: valider ? "valider" : "refuser", importIds: lotsDuNom)
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminComptesUserIdTraiter(
                path: .init(userId: id), body: .json(corps))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.annonce.map(PhraseAvis.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func accueillir(
        _ id: Int, _ accueil: AccueilArrivant, dans installation: Installation
    ) async throws -> String? {
        let corps = Components.Schemas.AccueilArrivantBody(
            ancienResident: accueil.ancienResident.nulSiVide, batiment: accueil.batiment.nulSiVide)
        // Une installation plus ancienne l'ignorerait, et la case ne s'y montre pas : rien ne part au groupe.
        let ajouts = installation.sert(.accueilAuGroupe) ? ["partager_whatsapp": accueil.auGroupe] : [:]
        let servie = try await CorpsServi.garder {
            try await CorpsEnvoye.completer(avec: ajouts) {
                try await appeler {
                    try await client(installation.adresse).postAdminUtilisateursUserIdAccueilArrivant(
                        path: .init(userId: id), body: .json(corps))
                }
            }
        }
        switch servie.sortie {
        case .ok: return Relecture.auDessusDuPlancher(GroupeServi.self, corps: servie.corps)?.groupe
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func traiterCommande(_ id: Int, accepter codes: [String]?, dans installation: Installation) async throws {
        let corps = Components.Schemas.CommandeAction(
            action: codes == nil ? "refuser" : "accepter", codes: codes ?? [])
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminCommandesAccesCmdIdTraiter(
                path: .init(cmdId: id), body: .json(corps))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension CompteEnAttente {
    /// Un compte de la file servie, noms affichés compris — le MÊME branchement pour le
    /// service réel et l'API simulée.
    init(_ user: Components.Schemas.UserRead) {
        self.init(
            id: user.id, prenom: user.prenom, nom: user.nom, statut: user.statut.brute,
            batimentNom: user.batimentNom, prenomAide: user.prenomAide, nomAide: user.nomAide,
            creeLe: user.creeLe, nomServi: user.nomAffiche, nomAideServi: user.nomAideAffiche)
    }
}
