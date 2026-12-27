// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

/// Ce que l'onglet Plan des lots demande au serveur (#747), réservé au conseil et à l'administration.
protocol ServicePlanLots: Sendable {
    /// GET /lots/schema-coupe : où se trouve chaque lot, dessiné ou non.
    func schemaEnCoupe(_ installation: Installation) async throws -> SchemaDeCoupe
    /// GET /plan/niveaux : les niveaux dessinés, et les lots de chacun.
    func niveauxDuPlan(_ installation: Installation) async throws -> [NiveauResume]
    /// GET /plan/niveaux/{id} : un niveau prêt à tracer.
    func niveauDuPlan(_ id: Int, dans installation: Installation) async throws -> EtagePlan
    /// GET /plan : le contour des bâtiments ; `nil` quand la résidence n'est pas située.
    func planDeResidence(_ installation: Installation) async throws -> PlanDeResidence?
}

/// Ce que l'onglet tient d'une lecture.
struct PlanDesLotsLu: Sendable {
    var schema: SchemaDeCoupe
    var niveaux: [NiveauResume]
    var residence: PlanDeResidence?
}

extension ServicePlanLots {
    /// La coupe et les niveaux ensemble, puis le contour : il ne fait qu'accompagner, et une relecture qui
    /// le rate garde celui d'avant.
    func lire(_ installation: Installation, apres ancien: PlanDesLotsLu?) async throws -> PlanDesLotsLu {
        async let schema = schemaEnCoupe(installation)
        async let niveaux = niveauxDuPlan(installation)
        let (coupe, dessines) = try await (schema, niveaux)
        let residence: PlanDeResidence?
        do { residence = try await planDeResidence(installation) } catch { residence = ancien?.residence }
        return PlanDesLotsLu(schema: coupe, niveaux: dessines, residence: residence)
    }
}

struct NiveauResume: Sendable, Equatable, Identifiable {
    let id: Int
    var batimentId: Int?
    var batiment: String
    var etage: Int
    var libelle: String
    var lots: [Int]
}

struct CaseDeLot: Sendable, Equatable, Identifiable {
    let id: Int
    var numero: String
    var numeroUsage: String?
    var libelleNature: String
    var nomCourant: String?
    var nom: String
    /// Les photos de la place (coprofirst#3856), servies au conseil seul.
    var photos: [String] = []

    /// La porte ou la place quand on la connaît, sinon le numéro de l'acte (`CaseLotPlan.svelte`).
    var repere: String { numeroUsage ?? numero }
}

struct RangeeDeLots: Sendable, Equatable {
    /// Vide : une rangée sans intitulé, que son bloc nomme déjà.
    var intitule: String
    var lots: [CaseDeLot]
}

/// Un bloc de la coupe : un bâtiment, un niveau de sous-sol, ou les lots sans bâtiment.
struct BlocDeCoupe: Sendable, Equatable, Identifiable {
    let id: String
    var titre: String
    var aide: String?
    /// Celles d'un niveau de sous-sol.
    var photos: [String] = []
    var rangees: [RangeeDeLots]
}

struct SchemaDeCoupe: Sendable, Equatable {
    var blocs: [BlocDeCoupe] = []

    var cases: [CaseDeLot] { blocs.flatMap(\.rangees).flatMap(\.lots) }

    /// Les lots dont le numéro, la porte ou le nom répond à tous les mots ; aucun pour une saisie vide.
    func trouves(_ recherche: String) -> [CaseDeLot] {
        guard !recherche.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return cases.filter {
            Recherche.contientTousLesMots([$0.numero, $0.numeroUsage, $0.nom], recherche)
        }
    }

    /// Le lot que la coupe amène à l'écran : le premier que la recherche trouve, dans l'ordre de la coupe,
    /// sinon celui désigné depuis sa fiche.
    func aAmener(recherche: String, designe: Int?) -> Int? {
        trouves(recherche).first?.id ?? designe
    }
}

struct PlanDeResidence: Sendable {
    var largeur: CGFloat
    var hauteur: CGFloat
    var parcelles: [[CGPoint]]
    var batiments: [ContourDeBatiment]
    var source: String
}

struct ContourDeBatiment: Sendable, Identifiable {
    let id: Int
    var points: [CGPoint]
    var centre: CGPoint
    /// `nil` : un bâtiment trop petit pour porter son nom sur le dessin.
    var libelle: String?
}
