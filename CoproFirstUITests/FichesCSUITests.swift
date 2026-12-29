// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Fiches (#746), contre l'API simulée (un compte du conseil) : la recherche, la fiche d'une
/// personne, puis d'une fiche à l'autre.
final class FichesCSUITests: XCTestCase {
    @MainActor
    private func ouvrirLesFiches(_ arguments: [String] = [], jusqua attendu: String) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        app.toucherLOnglet(app.elementAcces("onglet.fiches"), jusqua: app.elementAcces(attendu))
        return app
    }

    /// La fiche d'une personne, sur une résidence qui sert l'arrivée déclarée (#837) ; en très grand texte, sa ligne
    /// est sous le bord.
    @MainActor
    private func ouvrirLaFiche(_ ligne: String, contrat: String = "4.28.0") -> XCUIApplication {
        let app = ouvrirLesFiches(["-contrat", contrat], jusqua: "fiches.recherche")
        XCTAssertTrue(app.amener(app.elementAcces(ligne), essais: 20), "la ligne de la personne")
        app.toucher(app.elementAcces(ligne), jusqua: app.elementAcces("fiche.titre"))
        return app
    }

    @MainActor
    func testDUnePersonneASonLotPuisAuProprietaire() throws {
        let app = ouvrirLesFiches(jusqua: "fiches.ligne.personne.12")
        LancementCaptures.capturer("cs-fiches-1-recherche")

        app.toucher(app.elementAcces("fiches.ligne.personne.12"), jusqua: app.elementAcces("fiche.titre"))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS 'Désirée MODÈLE'")).firstMatch.apparait(),
            "tous les occupants du lot, pas le premier seul")
        XCTAssertFalse(app.elementAcces("arrivee.completer").exists, "une résidence antérieure n'en dit rien (#837)")
        LancementCaptures.capturer("cs-fiches-2-personne")

        app.toucher(app.elementAcces("fiche.lien.lot.31"), jusqua: app.libelleAcces("Agence de la Gare"))
        LancementCaptures.capturer("cs-fiches-3-lot")
        app.toucher(app.elementAcces("fiche.lien.personne.12"), jusqua: app.libelleAcces("Suspension jusqu’au"))
    }

    /// Un lot et un badge partagés, un dossier ouvert par un autre (#755) : chaque nom mène à sa fiche.
    @MainActor
    func testChaqueNomMeneASaFiche() throws {
        let app = ouvrirLesFiches(jusqua: "fiches.ligne.personne.11")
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
        let app = ouvrirLesFiches(jusqua: "fiches.compte")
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
        let app = ouvrirLesFiches(jusqua: "fiches.ligne.personne.11")
        let camille = app.elementAcces("fiches.ligne.personne.11")
        app.choisir(
            app.descendants(matching: .any)["À vérifier seulement"],
            dans: app.elementAcces("fiches.filtre.averifier"), jusqua: app.elementAcces("fiches.effacer"))
        XCTAssertTrue(camille.disparait(), "rien à vérifier chez Camille")
        app.toucher(app.elementAcces("fiches.effacer"), jusqua: camille)

        app.toucher(app.descendants(matching: .any)["Lots"], jusqua: app.elementAcces("fiches.ligne.lot.15"))
        LancementCaptures.capturer("cs-fiches-4-lots")
    }

    /// (#837) La fiche d'un locataire qui a dit son arrivée prépare son bail : Espace CS › Baux s'ouvre sur le
    /// formulaire, son lot coché et son compte en place de ses coordonnées.
    @MainActor
    func testLaFicheDUnLocatairePrepareSonBail() throws {
        let app = ouvrirLaFiche("fiches.ligne.personne.12")
        let preparer = app.elementAcces("arrivee.bail.31")
        XCTAssertTrue(app.amener(preparer, essais: 20), "le lot retrouvé")
        LancementCaptures.capturer("arrivee-6-fiche-locataire")
        let lot = app.elementRetenu("arrivant.lot.31")
        app.toucher(preparer, jusqua: lot)
        LancementCaptures.capturer("arrivee-7-bail-prepare")
        app.toucher(app.elementAcces("arrivant.enregistrer"), jusqua: app.libelleAcces("Bail créé"))
    }

    /// (#837) Un achat se règle bien par bien, et un lot de la société ne se rattache que coché.
    @MainActor
    func testLaFicheDUnAcheteurSeRegleBienParBien() throws {
        let app = ouvrirLaFiche("fiches.ligne.personne.11")
        let traite = app.elementAcces("arrivee.traite.3")
        XCTAssertTrue(app.amener(traite, essais: 20), "la cave déclarée")
        LancementCaptures.capturer("arrivee-8-fiche-achat")
        app.toucher(traite)
        XCTAssertTrue(traite.disparait(), "la cave n'attend plus")
        XCTAssertTrue(app.elementAcces("arrivee.traite.4").apparait(), "le parking, si")

        let lot = app.elementAcces("arrivee.societe.73")
        XCTAssertTrue(app.amener(lot, essais: 20))
        app.retenir(lot)
        let rattacher = app.elementAcces("arrivee.rattacher")
        XCTAssertTrue(app.amener(rattacher))
        app.toucher(rattacher)
        XCTAssertTrue(rattacher.disparait(), "plus aucun lot à rattacher")
    }

    /// (#873) Sous les lots d'un compte actif, celui que son nom ne suffit pas à lui attribuer se rattache coché.
    @MainActor
    func testLaFicheRattacheUnLotDuNom() throws {
        let app = ouvrirLaFiche("fiches.ligne.personne.11", contrat: "4.33.0")
        let lot = app.elementAcces("lots-du-nom.84")
        XCTAssertTrue(app.amener(lot, essais: 20), "le lot à ce nom de famille")
        app.retenir(lot)
        let rattacher = app.elementAcces("lots-du-nom.rattacher")
        XCTAssertTrue(app.amener(rattacher))
        LancementCaptures.capturer("873-3-fiche")
        app.toucher(rattacher)
        XCTAssertTrue(rattacher.disparait(), "plus aucun lot à confirmer")
    }
}
