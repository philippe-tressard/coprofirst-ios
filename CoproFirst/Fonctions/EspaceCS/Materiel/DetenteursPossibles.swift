// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// À qui une clé ou un matériel se confie (`chargerDetenteurs` du site) : les comptes ACTIFS, par
/// nom, et les entreprises du carnet qui ne sont pas archivées — lus par les services de leurs
/// menus (`GET /admin/utilisateurs`, `GET /prestataires`), jamais par une route de plus.
struct DetenteursPossibles: Equatable, Sendable {
    struct Choix: Identifiable, Hashable, Sendable {
        let id: Int
        let nom: String
    }
    var comptes: [Choix]
    var prestataires: [Choix]

    init(utilisateurs: [UtilisateurAdmin], prestataires: [Prestataire]) {
        comptes = utilisateurs.filter(\.actif).sorted(by: EtatUtilisateursAdmin.parNom)
            .map { Choix(id: $0.id, nom: $0.nomAffiche) }
        self.prestataires = prestataires.map { Choix(id: $0.id, nom: $0.nom) }
    }
}

extension ServiceCoproFirst {
    func detenteursPossibles(_ installation: Installation) async throws -> DetenteursPossibles {
        guard let comptes = self as? any ServiceUtilisateursAdmin, let carnet = self as? any ServicePrestataires
        else { throw ErreurService.inattendue(501) }
        async let utilisateurs = comptes.utilisateurs(installation)
        async let entreprises = carnet.prestataires(installation, archives: false)
        return try await DetenteursPossibles(utilisateurs: utilisateurs, prestataires: entreprises)
    }
}

/// La saisie de « Confier à… » : à qui (un seul des trois), et jusqu'à quand.
struct SaisieRemise: Equatable {
    enum Genre: String, CaseIterable, Identifiable {
        case compte, prestataire, exterieur
        var id: String { rawValue }
    }
    var genre = Genre.compte
    var compte: Int?
    var prestataire: Int?
    var personne = SaisiePersonneExterieure()
    var retour = SaisieRetour()

    /// Ce qui part — `nil` tant qu'il manque le destinataire du genre retenu. Seul CE genre part :
    /// un compte choisi puis une personne saisie n'envoient que la personne.
    func remise(de sortie: Detention?) -> RemiseObjet? {
        let destinataire: RemiseObjet.Destinataire? =
            switch genre {
            case .compte: compte.map(RemiseObjet.Destinataire.compte)
            case .prestataire: prestataire.map(RemiseObjet.Destinataire.prestataire)
            case .exterieur: personne.incomplete ? nil : .exterieur(personne)
            }
        return destinataire.map { RemiseObjet(a: $0, sortie: sortie?.id, retour: retour.attendu) }
    }
}
