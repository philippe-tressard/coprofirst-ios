// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

/// Un étage dessiné du plan des lots (#747), tel que le serveur le sert : des mètres, aucune règle refaite.
struct EtagePlan: Sendable {
    let id: Int
    var batimentId: Int?
    var batiment: String
    var libelle: String
    var lots: [Int]
    var cadre: CGRect
    var orientations = OrientationsDuPlan()
    var contours: [[CGPoint]] = []
    var zones: [ZoneDuPlan] = []
    var entrees: [EntreeDuPlan] = []
    var signes: [SigneDuPlan] = []
    var legende: [TeinteNommee] = []
    var signesDeLegende: [SigneNomme] = []
    var portions: [PortionDuPlan] = []

    /// L'étage, ou une vue par bâtiment qui dessert un de ces lots : un sous-sol commun court sous toute la
    /// résidence, et une place s'y lit sur la portion que le serveur sert (`plan/portions.ts`).
    func vues(pour ids: Set<Int>) -> [EtagePlan] {
        let siennes = portions.filter { !ids.isDisjoint(with: $0.lots) }
        guard !siennes.isEmpty else { return [self] }
        return siennes.map { portion in
            var vue = self
            (vue.batimentId, vue.batiment) = (portion.batimentId, portion.batiment)
            (vue.cadre, vue.lots) = (portion.cadre, portion.lots)
            return vue
        }
    }

    /// Les lots de ces `ids` dont la pièce dessinée réunit plusieurs lots : leur emplacement exact n'y est pas.
    func partages(parmi ids: Set<Int>) -> [String] {
        zones.filter(\.partagee).flatMap(\.lots).filter { ids.contains($0.id) }.map(\.nom)
    }
}

/// Les côtés nommés autour du dessin (« Rue », « Jardin »).
struct OrientationsDuPlan: Sendable, Equatable {
    var haut: String?
    var droite: String?
    var gauche: String?
    var bas: String?
}

struct ZoneDuPlan: Sendable, Identifiable {
    let id: Int
    var teinte: String
    var libelle: String
    var centre: CGPoint
    var points: [CGPoint]
    /// Ses portes : chacune, les points de son seuil.
    var seuils: [[CGPoint]] = []
    var lots: [LotDeZoneDuPlan] = []
    var partagee = false
}

struct LotDeZoneDuPlan: Sendable, Identifiable {
    let id: Int
    var nom: String
}

struct EntreeDuPlan: Sendable {
    var depuis: CGPoint
    var vers: CGPoint
    var libelle: String
    /// Faux aux étages que la porte ne dessert pas de plain-pied : la flèche est petite et grise.
    var aCeNiveau: Bool
}

struct SigneDuPlan: Sendable {
    var nature: String
    var point: CGPoint
    var angle: Int?
    var libelle: String
    var texte: String?
}

struct TeinteNommee: Sendable {
    var teinte: String
    var libelle: String
}

struct SigneNomme: Sendable {
    var nature: String
    var libelle: String
}

struct PortionDuPlan: Sendable {
    var batimentId: Int
    var batiment: String
    var cadre: CGRect
    var lots: [Int]
}
