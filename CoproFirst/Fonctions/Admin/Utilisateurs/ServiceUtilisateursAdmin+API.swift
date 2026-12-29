// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// « Utilisateurs » par le client GÉNÉRÉ : chaque réponse se lit par son type
/// (`gestes_roles`, `communaute_banni` au contrat depuis 1.18.0, #89).
extension ServiceAPI: ServiceUtilisateursAdmin {
    func utilisateurs(_ installation: Installation) async throws -> [UtilisateurAdmin] {
        let servie = try await appeler {
            try await CorpsServi.garder { try await client(installation.adresse).getAdminUtilisateurs() }
        }
        switch servie.sortie {
        case .ok(let ok): return UtilisateurAdmin.lus(try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func bannirCommunaute(_ id: Int, interdit: Bool, dans installation: Installation) async throws -> BanCommunaute {
        let sortie = try await appeler {
            try await client(installation.adresse).patchAdminUtilisateursUserIdBanCommunaute(
                path: .init(userId: id), body: .json(.init(interdit: interdit)))
        }
        switch sortie {
        case .ok(let ok): return BanCommunaute(try ok.body.json)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func envoyerLienDeMotDePasse(a courriel: String, dans installation: Installation) async throws {
        let client = client(installation.adresse)
        switch try await appeler({
            try await client.postAuthMotDePasseOublie(body: .json(.init(email: courriel)))
        }) {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    /// Deux routes, deux sorties générées : chacune se lit par son type, comme ailleurs.
    func changerRole(
        _ id: Int, role: String, geste: GesteRole, motDePasse: String?, dans installation: Installation
    ) async throws {
        let client = client(installation.adresse)
        let corps = Components.Schemas.RoleAction(role: role)
        switch geste {
        case .ajouter:
            // Le mot de passe est au-dessus du plancher ; `nil`, il n'ajoute rien au corps.
            let preuve = PreuveDuRole(motDePasseActuel: motDePasse)
            switch try await CorpsEnvoye.completer(avec: preuve, {
                try await appeler {
                    try await client.postAdminUtilisateursUserIdAjouterRole(path: .init(userId: id), body: .json(corps))
                }
            }) {
            case .ok: return
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        case .retirer:
            switch try await appeler({
                try await client.postAdminUtilisateursUserIdRetirerRole(path: .init(userId: id), body: .json(corps))
            }) {
            case .ok: return
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
            }
        }
    }

    func confirmerNom(_ id: Int, dans installation: Installation) async throws {
        // Le corps généré VIDE, plus ce seul champ : le serveur agit sur tout champ présent.
        let sortie = try await CorpsEnvoye.completer(avec: NomConfirme(nomConfirme: true)) {
            try await appeler {
                try await client(installation.adresse).patchAdminUtilisateursUserId(
                    path: .init(userId: id), body: .json(.init()))
            }
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func relancerRapprochement(_ id: Int, dans installation: Installation) async throws -> PhraseAvis {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminUtilisateursUserIdAutoMatch(path: .init(userId: id))
        }
        switch sortie {
        case .ok(let ok): return PhraseAvis(try ok.body.json.annonce)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func supprimerUtilisateur(_ id: Int, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteAdminUtilisateursUserId(path: .init(userId: id))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

/// Les champs envoyés au-dessus du plancher (contrat 4.34.0, #859).
private struct PreuveDuRole: Encodable { let motDePasseActuel: String? }
private struct NomConfirme: Encodable { let nomConfirme: Bool }
