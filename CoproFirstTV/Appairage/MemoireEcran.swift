// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// L'appairage gardé d'un lancement à l'autre (#218, lot 3) : la résidence et le jeton de
/// l'écran, au Trousseau de l'appareil (`CoffreTrousseau`, jamais synchronisé), jamais dans
/// les réglages. Rallumée, l'Apple TV reprend la diffusion sans personne devant elle.
struct MemoireEcran {
    /// Ce que l'écran garde : où il lit, avec quoi, et ce que son jeton ouvre.
    struct Appairage: Codable, Equatable, Sendable {
        let residence: Installation
        let jeton: JetonMasque
        /// `tv` : le Fil du compte (#443) ; `ecran` : les affiches d'un écran de hall. Un appairage
        /// gardé avant #443 n'en dit rien : `ecran` — il ne se perd pas à la mise à jour.
        let portee: PorteeAppareil

        init(residence: Installation, jeton: JetonMasque, portee: PorteeAppareil) {
            self.residence = residence
            self.jeton = jeton
            self.portee = portee
        }

        init(from decoder: any Decoder) throws {
            let lu = try decoder.container(keyedBy: CodingKeys.self)
            residence = try lu.decode(Installation.self, forKey: .residence)
            jeton = try lu.decode(JetonMasque.self, forKey: .jeton)
            portee = try lu.decodeIfPresent(PorteeAppareil.self, forKey: .portee) ?? .ecran
        }
    }

    private static let cle = "ecran-de-hall"
    let coffre: any CoffreDuCompte

    func lire() -> Appairage? {
        coffre.lire(Self.cle).flatMap { try? JSONDecoder().decode(Appairage.self, from: $0) }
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
