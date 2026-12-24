// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Fiches (#746), contre l'API simulée (un compte du conseil) : la recherche, la fiche d'une
/// personne, puis d'une fiche à l'autre, quand la résidence sert le contrat 4.4.0 (`-contrat`) ; au-dessous,
/// l'onglet le dit et renvoie au site.
final class FichesCSUITests: XCTestCase {
    @MainActor
    private func ouvrirLesFiches(_ arguments: [String] = [], jusqua attendu: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        app.toucherLOnglet(app.elementAcces("onglet.fiches"), jusqua: app.elementAcces(attendu))
        return app
    }

    @MainActor
    func testDUnePersonneASonLotPuisAuProprietaire() throws {
        let app = ouvrirLesFiches(["-contrat", "4.4.0"], jusqua: "fiches.ligne.personne.12")
        LancementCaptures.capturer("cs-fiches-1-recherche")

        app.toucher(app.elementAcces("fiches.ligne.personne.12"), jusqua: app.elementAcces("fiche.titre"))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS 'Désirée MODÈLE'")).firstMatch.apparait(),
            "tous les occupants du lot, pas le premier seul")
        LancementCaptures.capturer("cs-fiches-2-personne")

        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.libelleAcces("Agence de la Gare"))
        LancementCaptures.capturer("cs-fiches-3-lot")
        app.toucher(app.elementAcces("fiche.lien.personne.12"), jusqua: app.libelleAcces("Suspension jusqu’au"))
    }

    /// Un lot et un badge partagés, un dossier ouvert par un autre (#755) : chaque nom mène à sa fiche.
    @MainActor
    func testChaqueNomMeneASaFiche() throws {
        let app = ouvrirLesFiches(["-contrat", "4.4.0"], jusqua: "fiches.ligne.personne.11")
        let alix = app.elementAcces("fiche.lien.personne.13")
        app.toucher(app.elementAcces("fiches.ligne.personne.11"), jusqua: alix)
        LancementCaptures.capturer("cs-fiches-6-coproprietaires")
        XCTAssertFalse(app.elementAcces("fiche.lien.personne.11").exists, "la fiche qu'on lit ne s'ouvre pas")

        let auteur = app.elementAcces("fiche.lien.personne.12")
        app.toucher(auteur, jusqua: app.libelleAcces("Suspension jusqu’au"))
    }

    /// Une personne sans compte a sa fiche (#765) : depuis la recherche, puis depuis la carte de son lot.
    @MainActor
    func testUnePersonneSansCompteASaFiche() throws {
        let ligne = "fiches.ligne.sans-compte.bail-8"
        let app = ouvrirLesFiches(["-contrat", "4.4.0"], jusqua: "fiches.compte")
        // La liste ne crée ses lignes qu'en approchant : au très grand texte, celle-ci est sous le pli.
        XCTAssertTrue(app.amener(app.elementAcces(ligne), essais: 20), "la personne sans compte")
        app.toucher(app.elementAcces(ligne), jusqua: app.libelleAcces("Un bail en cours"))
        LancementCaptures.capturer("cs-fiches-7-sans-compte")
        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.libelleAcces("Agence de la Gare"))
        app.toucher(
            app.elementAcces("fiche.lien.sans-compte.bail-8"), jusqua: app.libelleAcces("Un bail en cours"))
    }

    @MainActor
    func testLaRechercheFiltreEtChangeDObjet() throws {
        let app = ouvrirLesFiches(["-contrat", "4.4.0"], jusqua: "fiches.ligne.personne.11")
        let camille = app.elementAcces("fiches.ligne.personne.11")
        app.choisir(
            app.descendants(matching: .any)["À vérifier seulement"],
            dans: app.elementAcces("fiches.filtre.averifier"), jusqua: app.elementAcces("fiches.effacer"))
        XCTAssertTrue(camille.disparait(), "rien à vérifier chez Camille")
        app.toucher(app.elementAcces("fiches.effacer"), jusqua: camille)

        app.toucher(app.descendants(matching: .any)["Lots"], jusqua: app.elementAcces("fiches.ligne.lot.15"))
        LancementCaptures.capturer("cs-fiches-4-lots")
    }

    @MainActor
    func testSousLaPorteLOngletRenvoieAuSite() throws {
        let app = ouvrirLesFiches(jusqua: "fiches.plusTard")
        XCTAssertFalse(app.elementAcces("fiches.recherche").exists)
        LancementCaptures.capturer("cs-fiches-5-porte-fermee")
    }
}
