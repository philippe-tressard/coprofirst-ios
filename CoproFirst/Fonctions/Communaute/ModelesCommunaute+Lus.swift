// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

// Ce que la Communauté LIT — un sondage de la liste, une idée, une petite annonce — et la
// seule lecture de leurs types générés. Deux lecteurs : l'iPhone (`ServiceAPI+Communaute`,
// l'API simulée) et l'Apple TV du compte (#443), qui compile ce fichier nommément
// (`project.yml`) : rien ici ne dépend de la navigation ni des onglets de l'iPhone.

/// Un sondage de la liste (`SondageRead`, typé dans le contrat).
struct SondageResume: Hashable, Sendable, Identifiable {
    let id: Int
    let question: String
    let description: String?
    let clotureLe: Date?
    let cloture: Bool
    let nbVotants: Int
    let archivee: Bool
    let creeLe: Date
    /// « Qui la lit », servie (`lecture`, contrat 1.22.0, #129) ; `nil` non servie.
    var lecture: Lecture?
    /// Son lieu (`perimetre_libelle`, contrat 1.24.0, #130) ; `nil` pour le défaut, ou non servi.
    var lieu: String?
}

/// Une idée (GET /idees, `IdeeRead`).
struct Idee: Codable, Hashable, Sendable, Identifiable {
    let id: Int
    let titre: String
    let description: String
    let auteurId: Int?
    let statut: String
    let creeLe: Date
    var nbVotes: Int
    var monVote: Bool
    let archivee: Bool?
    var reponses: [ReponseCommunaute]?
    /// « Qui la lit », servie (`lecture`, contrat 1.22.0, #129) ; `nil` non servie.
    var lecture: Lecture?
    /// Son lieu (`perimetre_libelle`, contrat 1.24.0, #130) ; `nil` pour le défaut, ou non servi.
    var lieu: String?
}

/// Une petite annonce (GET /annonces, `AnnonceRead`).
struct Annonce: Codable, Hashable, Sendable, Identifiable {
    let id: Int
    let titre: String
    let description: String
    let typeAnnonce: String
    let categorie: String
    /// Le prix en CENTIMES ENTIERS (`prix_centimes`, contrat 2.13.0, coprofirst#3011) — plus
    /// de flottant (#376) ; rendu en euros par `FormatsDuSite.montant(centimes:)`.
    let prixCentimes: Int?
    let negotiable: Bool?
    let photos: [String]?
    var statut: String
    /// Le nom de l'auteur tel que le SERVEUR l'affiche (`auteur_affiche`, contrat 1.25.0, #378).
    let auteurAffiche: String?
    /// Absent quand l'auteur masque ses coordonnées.
    let auteurEmail: String?
    let estAuteur: Bool?
    /// Supprimer : ce que la route accepte de CE lecteur (`peut_supprimer`, l'auteur ou le
    /// conseil) — servi, jamais déduit des rôles (#83).
    let peutSupprimer: Bool
    let archivee: Bool?
    let creeLe: Date
    var reponses: [ReponseCommunaute]?
    /// « Qui la lit », servie (`lecture`, contrat 1.22.0, #129) ; `nil` non servie.
    var lecture: Lecture?
    /// Son lieu (`perimetre_libelle`, contrat 1.24.0, #130) ; `nil` pour le défaut, ou non servi.
    var lieu: String?
    /// Son auteur (`auteur_id`) : « Masquer ce que publie… » le vise (#286).
    var auteurId: Int?
}

extension SondageResume {
    init(_ lu: Components.Schemas.SondageRead) {
        self.init(
            id: lu.id, question: lu.question, description: lu.description, clotureLe: lu.clotureLe,
            cloture: lu.cloture ?? false, nbVotants: lu.nbVotants ?? 0, archivee: lu.archivee ?? false,
            creeLe: lu.creeLe)
        (lecture, lieu) = (lu.lecture.map(Lecture.init), LieuServi.lieu(lu.perimetreLibelle))
    }
}

// Le contrat 1.5.0 type les idées et les annonces (`IdeeRead`, `AnnonceRead`) : elles se
// lisent par leurs types générés — le client a déjà décodé leurs dates. Les relire par
// `Relecture` réencodait ces dates en nombre (bogue du 06/11/2026). L'API simulée passe
// par ces mêmes branchements (`FixturesCommunaute`). Qui les lit et leur lieu (#129,
// #130) sont au contrat depuis 1.22.0 et 1.24.0 : lus par le type généré.
extension Idee {
    init(_ lue: Components.Schemas.IdeeRead) {
        self.init(
            id: lue.id, titre: lue.titre, description: lue.description, auteurId: lue.auteurId, statut: lue.statut,
            creeLe: lue.creeLe, nbVotes: lue.nbVotes ?? 0, monVote: lue.monVote ?? false, archivee: lue.archivee,
            reponses: lue.reponses?.map(ReponseCommunaute.init))
        (lecture, lieu) = (lue.lecture.map(Lecture.init), LieuServi.lieu(lue.perimetreLibelle))
    }
}

extension Annonce {
    init(_ lue: Components.Schemas.AnnonceRead) {
        self.init(
            id: lue.id, titre: lue.titre, description: lue.description, typeAnnonce: lue.typeAnnonce.brute,
            categorie: lue.categorie.brute, prixCentimes: lue.prixCentimes, negotiable: lue.negotiable,
            photos: lue.photos,
            statut: lue.statut.brute, auteurAffiche: lue.auteurAffiche,
            auteurEmail: lue.auteurEmail, estAuteur: lue.estAuteur, peutSupprimer: lue.peutSupprimer ?? false,
            archivee: lue.archivee, creeLe: lue.creeLe,
            reponses: lue.reponses?.map(ReponseCommunaute.init))
        (lecture, lieu, auteurId) = (lue.lecture.map(Lecture.init), LieuServi.lieu(lue.perimetreLibelle), lue.auteurId)
    }
}

extension Annonce {
    /// Le nom de l'auteur tel que le serveur l'affiche (`auteur_affiche`), jamais composé ici
    /// (#378) ; `nil` s'il n'est pas servi, comme l'Android (coprofirst-android#356).
    var auteur: String? {
        let nom = FormatsDuSite.nom(servi: auteurAffiche)
        return nom == FormatsDuSite.tiret ? nil : nom
    }
}
