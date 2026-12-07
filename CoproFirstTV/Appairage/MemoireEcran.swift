// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// L'appairage gardé d'un lancement à l'autre (#218, lot 3) : la résidence et le jeton de
/// l'écran, au Trousseau de l'appareil (`CoffreTrousseau`, jamais synchronisé), jamais dans
/// les réglages. Rallumée, l'Apple TV reprend la diffusion sans personne devant elle.
struct MemoireEcran {
    /// Ce que la TV garde : où elle lit, et avec quoi — un jeton de portée « tv », le Fil du
    /// compte (#443), la seule que l'app serve (#464).
    struct Appairage: Codable, Equatable, Sendable {
        let residence: Installation
        let jeton: JetonMasque

        init(residence: Installation, jeton: JetonMasque) {
            self.residence = residence
            self.jeton = jeton
        }

        /// La portée se range avec le jeton : elle seule distingue la TV du compte d'un écran de
        /// hall gardé d'avant la coupure (« ecran », ou rien avant #443), qui ne se relit pas.
        private static let portee = "tv"

        init(from decoder: any Decoder) throws {
            let lu = try decoder.container(keyedBy: ClesDeLAppairage.self)
            guard try lu.decodeIfPresent(String.self, forKey: .portee) == Self.portee else {
                throw DecodingError.dataCorruptedError(
                    forKey: .portee, in: lu, debugDescription: "un écran de hall d'avant la coupure (#464)")
            }
            residence = try lu.decode(Installation.self, forKey: .residence)
            jeton = try lu.decode(JetonMasque.self, forKey: .jeton)
        }

        func encode(to encoder: any Encoder) throws {
            var ecrit = encoder.container(keyedBy: ClesDeLAppairage.self)
            try ecrit.encode(residence, forKey: .residence)
            try ecrit.encode(jeton, forKey: .jeton)
            try ecrit.encode(Self.portee, forKey: .portee)
        }
    }

    /// Ce qu'il reste d'un appairage qui ne se relit plus : sa résidence.
    private struct Residence: Decodable { let residence: Installation }

    private static let cle = "ecran-de-hall"
    let coffre: any CoffreDuCompte

    func lire() -> Appairage? {
        coffre.lire(Self.cle).flatMap { try? JSONDecoder().decode(Appairage.self, from: $0) }
    }

    /// Un écran de hall gardé d'avant la coupure (#464, coprofirst#3185) — un jeton que le
    /// serveur refuse désormais partout (401) : sa résidence, pour redemander un code sans
    /// nouvelle saisie ; `nil` s'il n'y a rien, ou un appairage de la TV du compte.
    func perime() -> Installation? {
        guard let donnees = coffre.lire(Self.cle), lire() == nil else { return nil }
        return (try? JSONDecoder().decode(Residence.self, from: donnees))?.residence
    }

    /// `false` : le Trousseau a refusé (un build sans signature) — l'écran diffuse quand même,
    /// il redemandera un appairage au prochain lancement.
    @discardableResult
    func ranger(_ appairage: Appairage) -> Bool {
        guard let donnees = try? JSONEncoder().encode(appairage) else { return false }
        return coffre.ranger(donnees, Self.cle)
    }

    func oublier() { coffre.effacer(Self.cle) }
}

/// Les clés d'un appairage rangé — la portée comprise, qu'aucune propriété ne porte.
private enum ClesDeLAppairage: String, CodingKey { case residence, jeton, portee }
