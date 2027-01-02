// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Matériel & clés, le stock des consommables (#927), contre l'API simulée : on en prend d'un
/// appui, on réapprovisionne, et la feuille dit ce qu'un stock peut encore tenir (#939).
final class StockUITests: XCTestCase {
    @MainActor
    private func ouvrirLesConsommables(taille: LancementCaptures.Taille? = nil) -> XCUIApplication {
        let app = LancementCaptures.lancer(taille: taille)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        let bandeau = app.elementAcces("materiel.bandeau.consommable")
        // Sa rubrique d'abord (#905), puis lui. Jamais `toucherLOnglet` : au très grand texte, il refuse un onglet
        // plus large que sa rangée (#912).
        let ongletMateriel = app.elementAcces("onglet.materiel")
        app.toucher(app.rubrique(de: "materiel"), jusqua: ongletMateriel, essais: 24)
        app.toucher(ongletMateriel, jusqua: bandeau, essais: 24)
        LancementCaptures.capturer("cs-stock-1-bandeaux")
        app.deplier(bandeau)
        XCTAssertTrue(app.elementAcces("materiel.objet.6").apparait(), "les stocks, dans leur bandeau")
        return app
    }

    @MainActor
    func testOnPrendDansLeStockPuisOnLeReapprovisionne() throws {
        let app = ouvrirLesConsommables()
        let ampoules = app.elementDisant("materiel.objet.6.etat", "12 en stock")
        XCTAssertTrue(ampoules.apparait(), "ce qu'il en reste, sur la carte repliée")
        XCTAssertFalse(app.elementAcces("materiel.objet.7.consommer").exists, "épuisé : rien à prendre")
        LancementCaptures.capturer("cs-stock-2-liste")

        // « J'en prends » : un de moins. Jamais rejoué : deux appuis en prendraient deux.
        app.toucher(app.elementAcces("materiel.objet.6.consommer"))
        XCTAssertTrue(app.elementDisant("materiel.objet.6.etat", "11 en stock").apparait(), "un de moins")

        // Les piles sont épuisées : « Réapprovisionner » est le geste de la carte ouverte.
        let piles = app.elementAcces("materiel.objet.7")
        XCTAssertTrue(app.amener(piles, essais: 20))
        app.deplier(piles)
        for absent in ["prendre", "confier", "vu", "historique"] {
            XCTAssertFalse(app.elementAcces("materiel.objet.7.\(absent)").sonde(), absent)
        }
        let nombre = app.elementAcces("materiel.stock.nombre")
        app.toucher(app.elementAcces("materiel.objet.7.reapprovisionner"), jusqua: nombre)
        app.saisirAuFocus("24", dans: nombre)
        app.toucher(
            app.elementAcces("materiel.stock.ajouter"),
            jusqua: app.elementDisant("materiel.objet.7.etat", "24 en stock"))
        XCTAssertTrue(nombre.disparait(), "la feuille se ferme : le serveur a pris l'ajout")
        LancementCaptures.capturer("cs-stock-3-reapprovisionne")
    }

    /// 990 en stock : 20 de plus ne tiennent pas, la feuille le dit ; 9, si (#939).
    @MainActor
    func testLaFeuilleDitLaLimiteDuStock() throws {
        let app = ouvrirLesConsommables()
        let vis = app.elementAcces("materiel.objet.8")
        XCTAssertTrue(app.amener(vis, essais: 20))
        app.deplier(vis)
        let nombre = app.elementAcces("materiel.stock.nombre")
        app.toucher(app.elementAcces("materiel.objet.8.reapprovisionner"), jusqua: nombre)
        let limite = app.elementAcces("materiel.stock.limite")
        XCTAssertFalse(limite.sonde(), "rien d'écrit : rien à reprocher")
        let inactif = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", "materiel.stock.ajouter"))
            .firstMatch
        XCTAssertTrue(inactif.apparait(), "rien à ajouter encore")

        app.saisirAuFocus("20", dans: nombre)
        XCTAssertTrue(
            app.elementDisant("materiel.stock.limite", "9 au plus").apparait(), "ce que le stock peut encore tenir")
        XCTAssertTrue(inactif.exists, "trop : rien ne part")
        LancementCaptures.capturer("cs-stock-4-limite")

        app.saisirAuFocus(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + "9", dans: nombre)
        XCTAssertTrue(limite.disparait(), "9 tiennent : plus rien à dire")
        XCTAssertTrue(inactif.disparait(), "le bouton se rallume")
        app.toucher(
            app.elementAcces("materiel.stock.ajouter"),
            jusqua: app.elementDisant("materiel.objet.8.etat", "999 en stock"))
    }

    /// Au plus grand texte, le clavier couvrait la phrase : il ne restait qu'un bouton gris (#939).
    @MainActor
    func testLaLimiteSeVoitAuDessusDuClavierAuPlusGrandTexte() throws {
        let app = ouvrirLesConsommables(taille: .ax5)
        let vis = app.elementAcces("materiel.objet.8")
        XCTAssertTrue(app.amener(vis, essais: 24))
        app.deplier(vis)
        let nombre = app.elementAcces("materiel.stock.nombre")
        app.toucher(app.elementAcces("materiel.objet.8.reapprovisionner"), jusqua: nombre, essais: 20)
        app.saisirAuFocus("20", dans: nombre)
        let limite = app.elementDisant("materiel.stock.limite", "9 au plus")
        XCTAssertTrue(limite.apparait(), "ce que le stock peut encore tenir")
        let clavier = app.keyboards.firstMatch
        XCTAssertTrue(clavier.exists, "le clavier reste ouvert : on corrige sans rien toucher")
        let couverte = { limite.frame.maxY > clavier.frame.minY }
        Attente.repeter(auPlus: 5, tantQue: couverte()) { app.immobile(limite) }
        XCTAssertFalse(couverte(), "la phrase, tout entière au-dessus du clavier")
    }
}
