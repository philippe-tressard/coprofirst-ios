// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ma demande de suppression de compte (`DemandeSuppressionRead`, coprofirst#2699).
/// Sous le contrat 4.39.0, la personne DEMANDE et l'administration de la résidence traite (12/11/2026) ; depuis, le
/// serveur efface aussitôt le compte de qui l'annonce (coprofirst#4291, #875).
struct DemandeSuppressionCompte: Hashable, Sendable {
    let id: Int
    /// `ouverte`, `traitee`, `retiree`.
    let statut: String
    let creeLe: Date
    let traiteeLe: Date?
    /// Le délai maximal annoncé pour la traiter, SERVI ; absent, la phrase s'en passe.
    let delaiJours: Int?
    /// Le serveur vient d'effacer le compte : la session se ferme. Absent, non.
    var compteEfface = false
}

/// `GET /auth/demande-suppression` : ma demande en cours (ou rien), le délai annoncé et
/// ce qui sera effacé — SERVIS : le site et l'app lisent le même texte (#166).
struct EtatSuppressionCompte: Hashable, Sendable {
    var demande: DemandeSuppressionCompte?
    let delaiJours: Int?
    /// Ce qui est effacé et ce qui reste, phrase par phrase.
    let consequences: [String]
    /// L'installation efface aussitôt. Décidé UNE fois, à la lecture, et renvoyé tel quel avec la saisie : ce qui
    /// part est ce que l'écran a dit.
    var immediat = false
    /// Les raisons proposées, facultatives, dans la langue du lecteur.
    var raisons: [RaisonDeSuppression] = []
}

struct RaisonDeSuppression: Hashable, Sendable {
    let code: String
    let libelle: String
}

/// Ce que la feuille envoie.
struct SaisieSuppression: Hashable, Sendable {
    var motDePasse = ""
    var motif = ""
    /// Le code d'une raison servie ; `nil`, non précisée.
    var raison: String?
    var immediat = false
}

/// Ce que le serveur en a fait.
enum IssueSuppression: Hashable, Sendable {
    /// Le compte n'existe plus.
    case efface
    /// La démonstration accepte le geste et garde ses comptes.
    case conserve
    /// L'administration traitera la demande.
    case demandee

    init(_ demande: DemandeSuppressionCompte) {
        if demande.compteEfface {
            self = .efface
        } else if demande.statut == Components.Schemas.StatutDemandeSuppression.Connue.traitee.rawValue {
            self = .conserve
        } else {
            self = .demandee
        }
    }
}

/// Ce que le geste « Supprimer mon compte » du Profil demande à une installation (#166).
/// Les trois routes sont au plancher ; l'effacement immédiat est derrière sa porte (`.suppressionImmediate`).
protocol ServiceSuppressionCompte: Sendable {
    func etatSuppression(_ installation: Installation) async throws -> EtatSuppressionCompte
    /// POST : le mot de passe confirme ; « Mot de passe incorrect. » et « déjà en cours » sont
    /// des phrases du serveur.
    func demanderSuppression(_ saisie: SaisieSuppression, dans installation: Installation) async throws
        -> DemandeSuppressionCompte
    /// DELETE : je retire ma demande tant qu'elle n'est pas traitée.
    func retirerDemandeSuppression(_ installation: Installation) async throws
}

extension Parcours {
    /// Les deux réalisations s'y conforment (`SuppressionCompteTests` le vérifie à la compilation).
    var serviceSuppressionCompte: any ServiceSuppressionCompte {
        // swiftlint:disable:next force_cast
        service as! any ServiceSuppressionCompte
    }
}

// MARK: - Lues du type généré, par le service réel ET par l'API simulée

extension DemandeSuppressionCompte {
    init(_ lu: Components.Schemas.DemandeSuppressionRead) {
        self.init(
            id: lu.id, statut: lu.statut.brute, creeLe: lu.creeLe, traiteeLe: lu.traiteeLe,
            delaiJours: lu.delaiAnnonceJours, compteEfface: lu.compteEfface ?? false)
    }

    var ouverte: Bool { statut == Components.Schemas.StatutDemandeSuppression.Connue.ouverte.rawValue }
    /// Un statut que l'app ne connaît pas (#444) : ni ouverte ni close, il se dit « à voir sur le
    /// site » — jamais comme aucune demande, qui rouvrirait le formulaire (#450).
    var inconnue: Bool { Components.Schemas.StatutDemandeSuppression.Connue(rawValue: statut) == nil }
}

extension EtatSuppressionCompte {
    init(_ lu: Components.Schemas.EtatDemandeSuppression, immediat: Bool) {
        let demande = lu.demande.map(DemandeSuppressionCompte.init)
        self.init(
            demande: demande.flatMap { $0.ouverte || $0.inconnue ? $0 : nil }, delaiJours: lu.delaiAnnonceJours,
            consequences: lu.consequences, immediat: immediat,
            // Une raison que l'app ne connaît pas ne saurait pas repartir : elle ne se propose pas.
            raisons: (immediat ? lu.raisons ?? [] : []).filter { $0.code.value1 != nil }
                .map { .init(code: $0.code.brute, libelle: $0.libelle) })
    }
}
