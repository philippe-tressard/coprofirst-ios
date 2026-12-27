// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Testing

@testable import CoproFirst

private func niveau(_ id: Int, _ batiment: String, _ bat: Int?, _ etage: Int, _ lots: [Int] = []) -> NiveauResume {
    NiveauResume(id: id, batimentId: bat, batiment: batiment, etage: etage, libelle: "\(etage)", lots: lots)
}

private let plan = NiveauxDuPlan(niveaux: [
    niveau(1, "Commun", nil, -1, [450]),
    niveau(2, "A", 1, 2, [15]),
    niveau(3, "A", 1, 0),
    niveau(4, "B", 2, 1),
    niveau(5, "B", 2, 2, [31]),
])

@Test func unSousSolCommunNEstPasUnBatimentEtSOuvreDansChacun() {
    #expect(plan.batiments == ["A", "B"])
    #expect(plan.etages(de: "B").map(\.id) == [1, 4, 5])
    #expect(NiveauxDuPlan(niveaux: [niveau(1, "Commun", nil, -1)]).batiments == ["Commun"])
}

@Test func sansRechercheLePremierBatimentSOuvreAuPlusPresDuSol() {
    #expect(plan.suivre([], depuis: nil) == .init(batiment: "A", niveau: 3))
}

@Test func uneRechercheMeneAuNiveauQuiPorteLeLotSansQuitterCeluiQuiLePorteDeja() {
    let depart = NiveauxDuPlan.Choix(batiment: "A", niveau: 3)
    #expect(plan.suivre([31], depuis: depart) == .init(batiment: "B", niveau: 5))
    // Le sous-sol commun garde le bâtiment ouvert.
    let enB = NiveauxDuPlan.Choix(batiment: "B", niveau: 4)
    #expect(plan.suivre([450], depuis: enB) == .init(batiment: "B", niveau: 1))
    let enA = NiveauxDuPlan.Choix(batiment: "A", niveau: 2)
    #expect(plan.suivre([15, 31], depuis: enA) == enA)
    // La recherche effacée, on reste où l'on est.
    #expect(plan.suivre([], depuis: enB) == enB)
}

@Test func apresUnLotDesigneLaRechercheMeneToujoursLePlan() {
    // Le site suit ce que la recherche trouve, et le lot demandé seulement sans elle (`suivre` de `PlanNiveaux`).
    let designe = NiveauxDuPlan.Choix(batiment: "A", niveau: 2)
    #expect(NiveauxDuPlan.aSuivre(trouves: [31], designe: 15) == [31])
    #expect(NiveauxDuPlan.aSuivre(trouves: [], designe: 15) == [15])
    #expect(NiveauxDuPlan.aSuivre(trouves: [], designe: nil).isEmpty)
    #expect(
        plan.suivre(NiveauxDuPlan.aSuivre(trouves: [31], designe: 15), depuis: designe)
            == .init(batiment: "B", niveau: 5))
}

@Test func unNiveauSupprimeQuitteLEcran() {
    let disparu = NiveauxDuPlan.Choix(batiment: "A", niveau: 999)
    #expect(plan.suivre([], depuis: disparu) == .init(batiment: "A", niveau: 3))
}

@Test func changerDeBatimentGardeLEtageQuandIlExiste() {
    #expect(plan.changer(pour: "B", depuis: .init(batiment: "A", niveau: 2)) == .init(batiment: "B", niveau: 5))
    // Sans le même étage : le plus proche du sol, et le plus bas à égalité, comme le site.
    #expect(plan.changer(pour: "B", depuis: .init(batiment: "A", niveau: 3)) == .init(batiment: "B", niveau: 1))
}

@Test func laCoupeRangeChaqueLotEtSeCherche() throws {
    let schema = try FixturesPlanLots.schema()
    #expect(schema.blocs.map(\.id) == ["batiment.1", "sous-sol.-2", "non-situes"])
    #expect(schema.cases.map(\.id) == [31, 15, 450, 90])
    #expect(schema.cases.map(\.repere) == ["31", "21", "5 & 6", "90"])
    #expect(schema.trouves("parking 5").map(\.id) == [450])
    #expect(schema.trouves("  ").isEmpty)
    // Les photos : celles du sous-sol et celles d'une place.
    #expect(schema.blocs.map(\.photos) == [[], ["/uploads/sous-sol.jpg"], []])
    #expect(schema.cases.flatMap(\.photos) == ["/uploads/place.jpg"])
}

@Test func unLotDemandeSeVoitDAssezPres() {
    let cadre = CGRect(x: 0, y: 0, width: 24, height: 16)
    let carre = { (cote: CGFloat) in [CGPoint(x: 1, y: 1), CGPoint(x: 1 + cote, y: 1 + cote)] }
    // Une petite forme grossit : un sixième de la largeur, quatre fois au plus.
    let grossi = { (cote: CGFloat) in
        GeometriePlan.zoom(GeometriePlan.vueSur(carre(cote), centre: .init(x: 1, y: 1), dans: cadre), dans: cadre)
    }
    #expect(grossi(2) == 2)
    #expect(grossi(0.5) == 4)
    // Une grande forme laisse le plan entier.
    #expect(GeometriePlan.vueSur(carre(8), centre: .init(x: 5, y: 5), dans: cadre) == cadre)
}

@Test func leContourNeSeTraceQuePourUneResidenceSituee() throws {
    let situee = try #require(try FixturesPlanLots.residence())
    #expect(situee.batiments.map(\.libelle) == ["Bât. A"])
    #expect(situee.parcelles.count == 1)
    #expect(PlanDeResidence(.init(hauteur: 1, largeur: 1, situe: false)) == nil)
}

@Test func lesDeuxNiveauxDeLAPISimuleeSeDessinent() throws {
    for resume in try FixturesPlanLots.resumes() {
        let etage = try #require(try FixturesPlanLots.niveau(resume.id))
        #expect(etage.zones.flatMap(\.lots).map(\.id) == resume.lots)
    }
}

@Test func lesDeuxServicesRealisentLePlanDesLots() {
    let _: any ServicePlanLots = ServiceAPI()
    let _: any ServicePlanLots = ServiceSimule(delai: .zero)
}
