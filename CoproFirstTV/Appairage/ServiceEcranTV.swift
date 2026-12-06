// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que l'Apple TV demande au serveur pour s'appairer (#218, lot 3 ; serveur coprofirst#2770,
/// #3182) : l'appairage sans saisie (RFC 8628), confirmé depuis le profil d'un compte (portée
/// « tv », Profil › Mes TV, #443). La lecture avec SON jeton, le Fil du compte, est
/// `ServiceFilDuHall`. L'écran de hall du conseil (portée « écran ») est coupé par le serveur
/// depuis le contrat 3.0.0 (coprofirst#3185), et retiré de l'app (#464).
protocol ServiceEcranTV: Sendable {
    /// POST /ecrans/appairage (public) : un code d'appareil secret et un code court à afficher.
    func demander(_ adresse: URL) async throws -> DemandeAppairageTV
    /// POST /ecrans/appairage/jeton : le jeton, une fois le code confirmé — de portée « tv »,
    /// la seule que le contrat connaisse (une autre ne se décode pas : refusée).
    func interroger(_ codeAppareil: String, _ adresse: URL) async throws -> ReponseAppairage
}

/// Ce que l'écran affiche et garde (`DemandeAppairage`) — rien sur l'installation.
struct DemandeAppairageTV: Equatable, Sendable {
    /// Le secret de l'écran, jamais affiché.
    let codeAppareil: String
    /// Le code à lire de loin (`BCDF-GHJK`), tel que le serveur le présente.
    let codeCourt: String
    /// Sa vie, en secondes (dix minutes).
    let expireDans: Int
    /// L'intervalle imposé entre deux interrogations, en secondes.
    let intervalle: Int
}

/// La réponse d'une interrogation (RFC 8628 §3.5) : le jeton, ou ce qu'il faut faire.
enum ReponseAppairage: Equatable, Sendable {
    case jeton(JetonMasque, expireLe: Date)
    /// Personne n'a encore confirmé : réinterroger après l'intervalle.
    case enAttente
    /// Trop tôt : l'intervalle a grandi de `ReponseAppairage.ralentissement` secondes.
    case ralentir
    /// Code inconnu ou échu : recommencer l'appairage.
    case inconnu

    /// Le `detail` d'un refus (400), tel que le serveur l'écrit (`appairage_ecran`).
    static func depuis(detail: String?) -> ReponseAppairage? {
        switch detail {
        case "en_attente": .enAttente
        case "ralentir": .ralentir
        case "inconnu": .inconnu
        default: nil
        }
    }

    /// Ce qu'ajoute le serveur à l'intervalle d'une interrogation pressée (`INTERVALLE`).
    static let ralentissement = 5
}
