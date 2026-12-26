// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Testing

@testable import CoproFirst

/// Les étages de « Où se trouve mon lot » (#747) : ce que l'app tire de `GET /plan/mes-niveaux`.
struct EtagePlanTests {
    @Test func lesDeuxServicesLeServent() {
        let _: any ServicePlan = ServiceAPI()
        let _: any ServicePlan = ServiceSimule()
    }

    @Test func lesCoordonneesSeLisentEnMetres() throws {
        let etage = try #require(try FixturesPlan.etages().first)
        #expect(etage.cadre == CGRect(x: 0, y: 0, width: 24, height: 16))
        #expect(etage.zones.map(\.points.count) == [4, 4, 4])
        #expect(etage.zones.first?.seuils == [[CGPoint(x: 8, y: 9), CGPoint(x: 9, y: 9)]])
        #expect(etage.entrees.first?.vers == CGPoint(x: 12, y: 15))
        #expect(etage.signes.map(\.nature) == ["extincteur"])
        #expect(etage.contours.first?.count == 4)
    }

    @Test func leLotDUnAutreResteMuet() throws {
        let voisins = try FixturesPlan.etages().flatMap(\.zones).filter { $0.teinte == "autre_lot" }
        #expect(!voisins.isEmpty)
        #expect(voisins.allSatisfy { $0.lots.isEmpty && $0.libelle.isEmpty })
    }

    @Test func unSousSolCommunSeMontreSurLaPortionDeSonBatiment() throws {
        let sousSol = try #require(try FixturesPlan.etages().last)
        let vues = sousSol.vues(pour: [450])
        #expect(vues.map(\.batiment) == ["Bât. B"])
        #expect(vues.first?.cadre == CGRect(x: 40, y: 0, width: 40, height: 30))
        #expect(sousSol.partages(parmi: [450]) == ["Place 5 & 6 (lot 450)"])
        #expect(sousSol.partages(parmi: [15]).isEmpty)
    }

    @Test func unEtageSansPortionSeMontreEntier() throws {
        let etage = try #require(try FixturesPlan.etages().first)
        #expect(etage.vues(pour: [15]).map(\.cadre) == [etage.cadre])
    }
}
