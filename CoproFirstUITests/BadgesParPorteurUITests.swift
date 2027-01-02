// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// « Badges & télécommandes » du conseil se plie par porteur (#929, `badges-par-porteur.spec.ts` du site). Les
/// règles : `ParcParPorteurTests` ; ici ce que l'écran montre, contre l'API simulée.
final class BadgesParPorteurUITests: XCTestCase {
    private static let basile = "cs.badges.porteur.vigik-2"
    private static let alix = "cs.badges.porteur.vigik-1"

    @MainActor
    private func ouvrir(taille: LancementCaptures.Taille? = nil, _ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(taille: taille, arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        // Sa rubrique l'ouvre : il en est le premier (#905). Jamais `toucherLOnglet` : au très grand texte, il refuse
        // un onglet plus large que sa rangée (#912).
        app.toucher(app.rubrique(de: "badges"), jusqua: app.elementAcces("cs.badges.recherche"), essais: 24)
        return app
    }

    @MainActor
    func testUnSeulPorteurOuvertAvecBadgesEtTelecommandes() throws {
        let app = ouvrir()
        let alix = app.elementAcces(Self.alix)
        XCTAssertTrue(app.amener(alix))
        XCTAssertTrue(alix.label.contains("2 accès"), "le compte se lit replié")
        XCTAssertEqual(alix.value as? String, "replié")
        XCTAssertFalse(app.elementAcces("cs.badge.vigik-1").exists, "replié à l'arrivée")
        LancementCaptures.capturer("cs-badges-porteurs-1-replies")

        app.deplier(alix)
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-1").apparait())
        XCTAssertTrue(app.elementAcces("cs.badge.telecommande-3").apparait(), "sa télécommande, sans autre geste")
        LancementCaptures.capturer("cs-badges-porteurs-2-ouvert")

        app.deplier(app.elementAcces(Self.basile))
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-2").apparait())
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-1").disparait(), "un seul porteur à la fois")
        app.replier(app.elementAcces(Self.basile))
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-2").disparait(), "retouché, il se replie")
    }

    @MainActor
    func testLaRechercheOuvreLeSeulPorteurTrouve() throws {
        let app = ouvrir()
        let recherche = app.elementAcces("cs.badges.recherche")
        app.saisir("TC-0042\n", dans: recherche)
        XCTAssertTrue(app.elementAcces("cs.badge.telecommande-3").apparait(), "seul : ouvert sans geste")
        XCTAssertTrue(app.elementAcces(Self.basile).disparait(), "la recherche filtre")
        LancementCaptures.capturer("cs-badges-porteurs-3-recherche")
    }

    /// Deux personnes au même nom ont chacune leur ligne : la clé servie les sépare (#937, coprofirst#4424).
    @MainActor
    func testDeuxHomonymesOntChacunLeurLigne() throws {
        let app = ouvrir(["-badges-homonyme"])
        let alix = app.elementAcces(Self.alix)
        let autre = app.elementAcces("cs.badges.porteur.vigik-10")
        XCTAssertTrue(alix.apparait())
        XCTAssertTrue(app.amener(autre), "une seconde ligne au même nom")
        XCTAssertTrue(alix.label.contains("Alix Exemple") && autre.label.contains("Alix Exemple"), "le même nom")

        app.deplier(autre)
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-10").apparait(), "son badge, et lui seul")
        XCTAssertFalse(app.elementAcces("cs.badge.vigik-1").exists, "l'homonyme reste replié")
        XCTAssertFalse(app.elementAcces("cs.badge.telecommande-3").exists)
        LancementCaptures.capturer("cs-badges-porteurs-5-homonymes")

        app.deplier(alix)
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-1").apparait())
        XCTAssertTrue(app.elementAcces("cs.badge.telecommande-3").apparait(), "le badge et la télécommande d'une clé")
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-10").disparait(), "un seul porteur à la fois")
    }

    /// Le porteur que personne ne connaît se cherche sous les mots de sa ligne, et ses accès ne redisent pas
    /// le tiret servi (#937).
    @MainActor
    func testLePorteurNonRenseigneSeChercheEtNeSeReditPas() throws {
        let app = ouvrir()
        app.saisir("non renseigné\n", dans: app.elementAcces("cs.badges.recherche"))
        let acces = app.elementAcces("cs.badge.telecommande-5")
        XCTAssertTrue(acces.apparait(), "seul à répondre : ouvert sans geste")
        XCTAssertTrue(app.elementAcces(Self.basile).disparait(), "la recherche filtre")
        let dits = acces.label.components(separatedBy: ", ")
        XCTAssertTrue(dits.contains("Place 105"), "l'accès se lit morceau par morceau : \(acces.label)")
        XCTAssertFalse(dits.contains("—"), "le tiret servi ne se redit pas sous « Porteur non renseigné »")
        LancementCaptures.capturer("cs-badges-porteurs-6-non-renseigne")
    }

    @MainActor
    func testAuTresGrandTexte() throws {
        let app = ouvrir(taille: .ax5)
        let alix = app.elementAcces(Self.alix)
        XCTAssertTrue(app.amener(alix, essais: 24))
        app.deplier(alix, essais: 24)
        XCTAssertTrue(app.elementAcces("cs.badge.vigik-1").apparait())
        LancementCaptures.capturer("cs-badges-porteurs-4-tres-grand-texte")
    }
}
