// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La fiche complète d'une personne (`FichePersonne`, #746, #755, #764).
struct FicheDePersonne: Hashable, Sendable {
    let compte: CompteDeFiche
    var lots: [LotDeFiche] = []
    var baux: [BailDeFiche] = []
    var mandats: [MandatDeFiche] = []
    var delegations: [DelegationDeFiche] = []
    var acces: [AccesDeFiche] = []
    var dossiers: [DossierDeFiche] = []
    var participation = ParticipationDeFiche()
    var commandes: [CommandeDeFiche] = []
    var demandeDeProfil = false
    var aVerifier: [ConstatDuLot] = []
}

/// La fiche d'une personne SANS compte (`FicheSansCompte`, #765, coprofirst#3972) : le copropriétaire que seul le
/// fichier des lots nomme, le locataire que seul un bail décrit. Ses lots sont réunis par son nom.
struct FicheSansCompte: Hashable, Sendable {
    let nomAffiche: String
    var liens: [String] = []
    var courriels: [String] = []
    var telephones: [String] = []
    /// Ce qui la nomme : `bail`, `fichier`.
    var sources: [String] = []
    var comptesDuMemeNom: [PersonneDeFiche] = []
    /// Deux homonymes sans compte partagent la fiche : la phrase servie le dit.
    var avertissement: String?
    var lots: [LotDeFiche] = []
    var baux: [BailDeFiche] = []
    var acces: [AccesDeFiche] = []
    var aVerifier: [ConstatDuLot] = []
}

/// La fiche complète d'un lot (`FicheLot`).
struct FicheDeLot: Hashable, Sendable {
    /// Ses caractéristiques, celles de Mes lots & accès (`CaracteristiquesDuLot`).
    let lot: LotDuCompte
    var nom: String
    var nature: String?
    var tantiemes: [String] = []
    var explication: String?
    var personnes: [PersonneDeFiche] = []
    var baux: [BailDeFiche] = []
    var mandats: [MandatDeFiche] = []
    var acces: [AccesDeFiche] = []
    var dossiers: [DossierDeFiche] = []
    var documents: [ElementDate] = []
    var aVerifier: [ConstatDuLot] = []

    /// « Bât. A · 3ème étage ».
    var situation: String? { SituationDeFiche.ligne(lot.batimentNom, lot.etageLibelle) }
}

/// Les morceaux présents d'une situation, joints ; rien quand aucun n'est servi.
enum SituationDeFiche {
    static func ligne(_ morceaux: String?...) -> String? {
        morceaux.compactMap { $0?.nulSiVide }.joined(separator: Separateur.point).nulSiVide
    }
}

struct CompteDeFiche: Hashable, Sendable {
    let id: Int
    let nomAffiche: String
    let courriel: String
    var telephone: String?
    var societe: String?
    var fonction: String?
    /// Le code du statut (sa teinte), et son libellé servi.
    var statut: String
    var statutLibelle: String?
    var roles: [String] = []
    var actif: Bool
    var courrielVerifie = false
    var fermeLe: Date?
    var creeLe: Date
    var derniereConnexion: Date?
    var habite: String?
    var proprietaireDeclare: String?
    /// `definitif`, `probatoire` ; `nil` : la Communauté lui est ouverte.
    var exclusion: String?
    var excluJusquAu: Date?
}

/// Une personne liée à un lot (`PersonneLiee`) : un compte, ou un nom connu sans compte.
struct PersonneDeFiche: Hashable, Sendable {
    /// Le compte, s'il en a un : sa fiche s'ouvre.
    var compte: Int?
    /// Sans compte, la référence de sa fiche (`fiche_sans_compte`, #765) ; rien : elle n'en a pas.
    var reference: String?
    let nom: String
    var lien: String?
    var courriel: String?
    var telephone: String?
    /// Connue par le fichier des lots ou un bail, sans compte. Ni compte ni source : un compte
    /// technique, que rien ne qualifie.
    var sansCompte = false
    var autresLots: [String] = []

    var fiche: FicheAOuvrir? { compte.map(FicheAOuvrir.personne) ?? reference.map(FicheAOuvrir.sansCompte) }
}

/// Un lot de la personne (`LotDeLaPersonne`), avec TOUS ses occupants (`occupants`) : `occupant`, le
/// premier seul, est déprécié au contrat 3.36.0 et ne se lit pas.
struct LotDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let nom: String
    var type: String?
    var situation: String?
    var lien: String?
    var occupants: [PersonneDeFiche] = []
    /// Ceux d'un lot partagé, la personne comprise ; vide quand il n'est qu'à elle (coprofirst#3954).
    var coproprietaires: [PersonneDeFiche] = []
}

struct BailDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let lotId: Int
    let lotNom: String
    let locataire: PersonneDeFiche
    let bailleur: PersonneDeFiche
    var statut: String
    var entree: String
    /// Faux : personne ne connaît la date, `entree` porte celle de la saisie (`Bail.entreeConnue`).
    var entreeConnue = true
    /// La sortie réelle, sinon la sortie prévue.
    var sortie: String?
    var objets: [ObjetRemis] = []
    var notes: String?
}

/// Une délégation d'une fiche : qui est aidé, qui aide — comme les autres personnes nommées, ouvrables quand leur
/// compte est servi.
struct DelegationDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let mandant: PersonneDeFiche
    let aidant: PersonneDeFiche
    let statut: LibelleTeinte
    var debut: String?
    var fin: String?
}

struct MandatDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let lotId: Int
    let lotNom: String
    let mandataire: PersonneDeFiche
    let bailleur: PersonneDeFiche
    var debut: String
    var fin: String?
    var actif: Bool
}

/// Un badge ou une télécommande de la fiche : l'accès du parc (Badges & télécommandes), et son lot.
struct AccesDeFiche: Hashable, Sendable, Identifiable {
    var acces: AccesDuParc
    var lotId: Int?
    /// Les porteurs qui ont un compte, un par un ; vide (stock, fichier des lots, prestataire) : `porteurNom`
    /// dit le reste (coprofirst#3954, #755).
    var porteurs: [PersonneDeFiche] = []
    /// Sur sa propre fiche, la note que le conseil ADRESSE à l'occupant (`note_occupant`, #792).
    var noteOccupant: String?
    var id: String { acces.id }
}

struct DossierDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let numero: String
    let titre: String
    var etat: String?
    var clos = false
    var lotNom: String?
    var auteur: PersonneDeFiche?
    var ouvertLe: Date
    var closLe: Date?
}

/// Un titre et sa date : un document du lot, un sondage voté, une idée, une annonce.
struct ElementDate: Hashable, Sendable, Identifiable {
    let id: Int
    let titre: String
    let date: Date
}

struct ParticipationDeFiche: Hashable, Sendable {
    /// Une part de la participation : le compte servi, et ses éléments.
    struct Part: Hashable, Sendable {
        var nombre = 0
        var elements: [ElementDate] = []
    }
    var sondages = Part()
    var idees = Part()
    var annonces = Part()
    var total: Int { sondages.nombre + idees.nombre + annonces.nombre }
}

struct CommandeDeFiche: Hashable, Sendable, Identifiable {
    let id: Int
    let type: String
    let quantite: Int
    var lotNom: String?
    let creeLe: Date
}
