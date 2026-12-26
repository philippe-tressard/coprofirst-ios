// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Testing

@testable import CoproFirst

/// Le cadre visible d'un plan (#747) : en mètres, sur des géométries inventées.
struct GeometriePlanTests {
    private let cadre = CGRect(x: 10, y: 20, width: 100, height: 50)

    @Test func laVueNeSortPasDuCadre() {
        let ecart = CGSize(width: 500, height: -500)
        let vue = GeometriePlan.deplacer(CGRect(x: 30, y: 30, width: 50, height: 25), de: ecart, dans: cadre)
        #expect(vue == CGRect(x: 60, y: 20, width: 50, height: 25))
    }

    @Test func lePointViseResteSousLeDoigt() {
        let point = CGPoint(x: 35, y: 30)
        let vue = GeometriePlan.zoomer(cadre, de: 2, autour: point, dans: cadre)
        #expect(vue.width == 50 && vue.height == 25)
        #expect((point.x - vue.minX) / vue.width == (point.x - cadre.minX) / cadre.width)
        #expect((point.y - vue.minY) / vue.height == (point.y - cadre.minY) / cadre.height)
    }

    @Test func leZoomEstBorne() {
        let centre = CGPoint(x: 60, y: 45)
        let pres = GeometriePlan.zoomer(cadre, de: 100, autour: centre, dans: cadre)
        #expect(GeometriePlan.zoom(pres, dans: cadre) == Mise.zoomPlanMax)
        #expect(GeometriePlan.zoomer(cadre, de: 0.1, autour: centre, dans: cadre) == cadre)
    }

    @Test func unTexteGardeSaTailleALEcranSansCouvrirLeDessin() {
        let place = CGSize(width: 400, height: 400)
        // 4 points par mètre : 20 points font 5 mètres, plafonnés au trentième de la vue.
        #expect(GeometriePlan.enMetres(.zone, vue: cadre, place: place) == 100.0 / 30)
        let pres = CGRect(x: 10, y: 20, width: 20, height: 10)
        #expect(GeometriePlan.enMetres(.zone, vue: pres, place: place) == 20.0 / 30)
        #expect(GeometriePlan.enMetres(.zone, vue: cadre, place: .zero) == 100.0 / 30)
    }

    @Test func unLongSousSolSOuvrePlusPresDeMonLot() {
        let long = CGRect(x: 0, y: 0, width: 200, height: 40)
        let place = CGSize(width: 400, height: 300)
        let vue = GeometriePlan.vueLisible(long, centre: CGPoint(x: 150, y: 20), taille: 2, place: place)
        #expect(vue.width < long.width)
        #expect(vue.contains(CGPoint(x: 150, y: 20)))
        #expect(GeometriePlan.vueLisible(cadre, centre: .zero, taille: 10, place: place) == cadre)
        #expect(GeometriePlan.vueLisible(long, centre: .zero, taille: 2, place: .zero) == long)
    }

    @Test(arguments: [(200.0, 20), (45.0, 10), (15.0, 5), (6.0, 2), (1.0, 1)])
    func laBarreDEchelleTientAuTiers(largeur: Double, metres: Int) {
        #expect(GeometriePlan.barreDEchelle(largeur: largeur) == metres)
    }
}
