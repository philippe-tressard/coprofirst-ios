// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Le profil par le client GÉNÉRÉ.
extension ServiceAPI: ServiceProfil {
    func compte(_ installation: Installation) async throws -> Compte {
        // Le corps gardé : un champ au-dessus du plancher s'y relit (coprofirst#4133).
        let client = client(installation.adresse)
        let servie = try await appeler { try await CorpsServi.garder { try await client.getAuthMe() } }
        switch servie.sortie {
        case .ok(let ok): return Compte(lu: try ok.body.json, corps: servie.corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func modifierIdentite(_ saisie: SaisieIdentite, ancienne: String, dans installation: Installation)
        async throws -> Bool {
        let nouvelle = saisie.changeAdresse(ancienne)
        // Un champ absent laisse le serveur inchangé : la société vidée part vide, comme sur le site, là où elle
        // sert à retrouver des lots (#837).
        let societe = saisie.societe.nulSiVide ?? (installation.sert(.plancher) ? "" : nil)
        let corps = Components.Schemas.MeUpdate(
            email: nouvelle ? saisie.email.trimmingCharacters(in: .whitespaces) : nil,
            fonction: saisie.fonction.nulSiVide, motDePasseActuel: nouvelle ? saisie.motDePasseActuel : nil,
            nom: saisie.nom.trimmingCharacters(in: .whitespaces),
            prenom: saisie.prenom.trimmingCharacters(in: .whitespaces),
            societe: societe, telephone: saisie.telephone.nulSiVide)
        try await modifier(corps, installation)
        return nouvelle
    }

    func changerMotDePasse(actuel: String, nouveau: String, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postAuthChangePassword(
                body: .json(.init(motDePasseActuel: actuel, nouveauMotDePasse: nouveau)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        // Le mot de passe actuel refusé, ou un nouveau trop faible : la phrase du serveur.
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func enregistrerPreferences(_ json: String, restreindre: Bool, dans installation: Installation) async throws {
        try await modifier(
            .init(preferencesNotifications: json, restreindreAMesBatiments: restreindre), installation)
    }

    func choisirSaisie(_ mode: String, dans installation: Installation) async throws {
        try await modifier(.init(saisieAffaire: mode), installation)
    }

    func choisirLangue(_ langue: Langue?, dans installation: Installation) async throws {
        try await modifier(.init(langue: langue?.rawValue ?? ""), installation)
    }

    func refuserTelemetrie(_ refus: Bool, dans installation: Installation) async throws {
        // `anonyme` : le texte affiché dit « vos visites sont comptées sans votre nom » (#871).
        let sortie = try await appeler {
            try await client(installation.adresse).patchAuthMeOptOutTelemetrie(
                body: .json(.init(anonyme: true, optOutTelemetrie: refus)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func fermerQuestionMesure(_ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postAuthQuestionMesureFermer()
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func reporterQuestionMesure(_ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postAuthQuestionMesurePlusTard()
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    /// Le JSON servi, écrit tel quel dans un fichier à partager (`Fichiers.Copie.export`).
    func exporterTelemetrie(_ installation: Installation) async throws -> URL {
        let sortie = try await appeler { try await client(installation.adresse).getAuthMeTelemetrie() }
        switch sortie {
        case .ok(let ok):
            let encodeur = JSONEncoder()
            encodeur.outputFormatting = [.prettyPrinted, .sortedKeys]
            let fichier = Fichiers.Copie.export.adresse
            try encodeur.encode(try ok.body.json).write(to: fichier, options: Fichiers.protection)
            return fichier
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func effacerTelemetrie(_ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteAuthMeTelemetrie()
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func demandesModification(_ installation: Installation) async throws -> [DemandeModification] {
        let sortie = try await appeler {
            try await client(installation.adresse).getAuthMeDemandesModification()
        }
        switch sortie {
        case .ok(let ok):
            return try ok.body.json.map {
                DemandeModification(
                    id: $0.id, etat: $0.statutDemande.brute, statutSouhaite: $0.statutSouhaite,
                    batimentSouhaite: $0.batimentNomSouhaite, motifRefus: $0.motifRefus, creeLe: $0.creeLe)
            }
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func demanderModification(statut: String?, batiment: Int?, motif: String, dans installation: Installation)
        async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postAuthMeDemandeModification(
                body: .json(.init(batimentIdSouhaite: batiment, motif: motif.nulSiVide, statutSouhaite: statut)))
        }
        switch sortie {
        case .created: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func batiments(_ installation: Installation) async throws -> [BatimentResidence] {
        let sortie = try await appeler { try await client(installation.adresse).getAuthBatiments() }
        switch sortie {
        // Typée par le contrat 1.5.0 (`BatimentPublic`) : lue par son type généré.
        case .ok(let ok): return try ok.body.json.map { BatimentResidence(id: $0.id, numero: $0.numero) }
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    /// La réponse n'est pas typée : le compte se relit ensuite.
    func changerPhoto(_ jpeg: Data, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).postUploadsAvatar(body: CorpsPhoto.avatar(jpeg: jpeg))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    /// Sans photo, le serveur répond 204 de même.
    func retirerPhoto(dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteUploadsAvatar()
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    private func modifier(_ corps: Components.Schemas.MeUpdate, _ installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).patchAuthMe(body: .json(corps))
        }
        switch sortie {
        case .ok: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }
}

extension Compte {
    init(lu moi: Components.Schemas.UserRead, corps: Data? = nil) {
        let relu = Relecture.auDessusDuPlancher(Champs.self, corps: corps)
        self.init(
            prenom: moi.prenom, nom: moi.nom, email: moi.email, telephone: moi.telephone, societe: moi.societe,
            fonction: moi.fonction, photo: moi.photoUrl, statut: moi.statut.brute,
            roles: (moi.roles ?? [moi.role.brute]), batimentNom: moi.batimentNom, actif: moi.actif,
            creeLe: moi.creeLe, derniereConnexion: moi.derniereConnexion, preferences: moi.preferencesNotifications,
            restreindreAMesBatiments: moi.restreindreAMesBatiments ?? false,
            nomServi: moi.nomAffiche,
            regleAutresBatimentsMail: relu?.regleAutresBatimentsMail?.valeur)
    }

    /// Le champ, au-dessus du plancher : facultatif, et illisible il ne fait tomber que lui.
    private struct Champs: Decodable, Sendable {
        let regleAutresBatimentsMail: Tolere<Bool>?
    }
}
