// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Profil › Mes TV (#443, serveur coprofirst#3182, au plancher depuis #473) : les TV du compte
/// connecté, quel que soit son profil — confirmer le code qu'affiche l'Apple TV, voir ses
/// TV, les retirer. Lui seul les voit ; le conseil ne les voit pas.
///
/// Au plancher depuis v3.133.14 (#473) : ces routes ne s'appellent que pour une installation qui
/// dit son contrat (`installation.sert(.plancher)`, Profil).
///
/// 🔴 Se déconnecter de l'iPhone NE RETIRE PAS la TV (décision du 29/11/2026) : aucune de
/// ces routes n'est appelée par la sortie — l'inverse de la montre (`LiaisonsMontre`).
protocol ServiceTelevisions: Sendable {
    /// GET /televisions : les TV du compte, la plus récente d'abord (le serveur trie).
    func televisions(dans installation: Installation) async throws -> [TelevisionDuCompte]
    /// POST /televisions : le code court affiché par la TV, et le nom qu'on lui donne.
    /// Rend le nom que portera la TV ; un code inconnu rend la phrase du serveur.
    func appairerTelevision(_ saisie: SaisieTelevision, dans installation: Installation) async throws -> String
    /// DELETE /televisions/{id} : son jeton cesse aussitôt de servir.
    func retirerTelevision(_ id: Int, dans installation: Installation) async throws
}

extension ServiceCoproFirst {
    /// Les deux réalisations s'y conforment (`TelevisionsTests` le vérifie à la compilation).
    var serviceTelevisions: (any ServiceTelevisions)? { self as? any ServiceTelevisions }
}

/// Une TV du compte (`TelevisionLue`) — jamais son jeton.
struct TelevisionDuCompte: Hashable, Sendable, Identifiable {
    let id: Int
    let nom: String
    let creeLe: Date
    /// La dernière lecture — `nil` tant qu'elle n'a rien lu.
    let vuLe: Date?
    /// Sans lecture d'ici là, elle se retire seule (échéance glissante, 30 jours).
    let expireLe: Date
}

extension TelevisionDuCompte {
    /// La seule lecture du type généré : le service réel et l'API simulée.
    init(_ lue: Components.Schemas.TelevisionLue) {
        self.init(id: lue.id, nom: lue.nom, creeLe: lue.creeLe, vuLe: lue.vuLe, expireLe: lue.expireLe)
    }
}

/// La saisie de « Appairer une TV » (`MesTelevisions.svelte`) : le code et le nom.
struct SaisieTelevision: Hashable, Sendable {
    /// Le code tel que la TV l'affiche (`BCDF-GHJK`) : tiret, espaces et casse libres.
    var code = ""
    var nom = ""

    /// Les huit lettres du code, comme le site les lit (`lettresDuCode`) — le serveur
    /// normalise de nouveau, et refuse ce qui ne désigne aucune demande.
    var lettres: String { String(code.uppercased().filter { $0.isASCII && $0.isUppercase }) }

    var nomSaisi: String { nom.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// La règle `complet` du site : huit lettres et un nom.
    var complete: Bool { lettres.count == Self.longueurCode && !nomSaisi.isEmpty }

    /// La longueur du code court (`LONGUEUR_CODE` du site et du serveur).
    static let longueurCode = 8
    /// La plus longue saisie d'un nom que le serveur accepte (`TelevisionDemandee.nom`).
    static let nomMax = 80
}
