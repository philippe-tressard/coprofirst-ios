// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// La liste et la fiche côte à côte, sur iPad en plein écran et EN PAYSAGE — classe de
/// taille régulière (#222) : la fiche s'ouvre à droite, la liste reste, sa carte soulignée.
/// En portrait, deux colonnes seulement : la barre et la page, la fiche poussée par-dessus
/// la liste comme sur l'iPhone (`FicheParDessus`) — `testEnPortrait…`.
///
/// Sautés sur iPhone : le test choisit son appareil, l'app ne lit que la classe de taille
/// et la forme de la fenêtre. Sur iPhone, les tests d'Affaires et du Fil prouvent la pile.
final class ListeEtFicheUITests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "liste et fiche : iPad en plein écran")
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    /// Le simulateur rendu en portrait : les classes suivantes l'attendent ainsi.
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    private func lancer(_ ecran: String, compte: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", ecran] + (compte.map { ["-compte", $0] } ?? [])
        app.launch()
        return app
    }

    /// Le rendu, gardé au résultat du passage : la PR le montre (`xcresulttool export attachments`).
    private func capture(_ nom: String, _ app: XCUIApplication) {
        let piece = XCTAttachment(screenshot: app.screenshot())
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)
    }

    /// Une fiche du conseil en ouvre une autre DANS sa colonne (#746) : poussée, elle prenait toute la page
    /// et la liste disparaissait. L'onglet ouvert reste à l'écran dans la barre rétrécie.
    @MainActor
    func testUneFicheEnOuvreUneAutreSansPerdreLaListe() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil"]
        app.launch()
        app.toucher(app.elementAcces("barre.espace-cs"), jusqua: app.elementAcces("onglet.validations"))
        let personne = app.elementAcces("fiches.ligne.personne.11")
        let onglet = app.elementAcces("onglet.fiches")
        app.toucherLOnglet(onglet, jusqua: personne)
        app.toucher(personne, jusqua: app.elementAcces("fiche.lien.lot.15"))
        XCTAssertLessThan(onglet.frame.maxX, app.elementAcces("fiche.titre").frame.minX, "l'onglet ouvert se voit")

        let retour = app.elementAcces("fiche.retour")
        app.toucher(app.elementAcces("fiche.lien.lot.15"), jusqua: retour)
        XCTAssertTrue(app.libelleAcces("Porte ou place").apparait(), "la fiche du lot")
        XCTAssertTrue(personne.exists, "la liste reste à côté")
        capture("fiches-lot-dans-la-colonne", app)
        app.toucher(retour, jusqua: app.elementAcces("fiche.lien.lot.15"))
        XCTAssertFalse(retour.exists, "revenu à la fiche de départ")
    }

    @MainActor
    func testUneAffaireSOuvreACoteDeLaListe() throws {
        let app = lancer("affaires")
        // Jusqu'à la carte : « Aucune sélection » ne prouvait pas que la page avait pris (#390).
        app.toucher(app.elementAcces("barre.mes-demandes"), jusqua: app.elementAcces("affaires.carte.A-0041"))
        XCTAssertTrue(app.staticTexts["Aucune sélection"].apparait(), "rien de choisi : la fiche vide")

        XCTAssertTrue(app.ouvrirAffaire(app.elementAcces("affaires.carte.A-0041"), numero: "A-0041"))
        XCTAssertTrue(app.elementAcces("affaires.carte.A-0040").exists, "la liste reste à côté")
        XCTAssertTrue(app.navigationBars["Mes dossiers"].exists, "la page garde son titre")
        // Le bandeau est au bas de la colonne de la fiche, pas sous la liste.
        let lien = app.elementAcces("affaire.partager").frame
        let liste = app.elementAcces("affaires.carte.A-0040").frame
        XCTAssertGreaterThan(lien.minX, liste.maxX, "le bandeau sous la fiche, à droite de la liste")
        XCTAssertGreaterThan(lien.minY, liste.minY, "au bas de la colonne")
        XCTAssertTrue(app.elementRetenu("affaires.carte.A-0041").apparait(), "sa carte est soulignée")
        capture("affaires-liste-et-fiche", app)

        // Une autre affaire dont l'API simulée sert le détail (FixturesDetailAffaire).
        XCTAssertTrue(
            app.ouvrirAffaire(app.elementAcces("affaires.carte.A-0038"), numero: "A-0038"),
            "une autre carte remplace la fiche")
        XCTAssertTrue(app.elementRetenu("affaires.carte.A-0038").apparait())
    }

    /// La page se reconstruit quand on la quitte (barre latérale), comme au pli d'un iPhone
    /// pliable : l'affaire ouverte se retrouve au retour (`MemoireDesSelections`, #119).
    @MainActor
    func testLAffaireOuverteSeRetrouveEnRevenantALaPage() throws {
        let app = lancer("affaires")
        app.toucher(app.elementAcces("barre.mes-demandes"), jusqua: app.elementAcces("affaires.carte.A-0041"))
        XCTAssertTrue(app.ouvrirAffaire(app.elementAcces("affaires.carte.A-0041"), numero: "A-0041"))

        app.toucher(app.elementAcces("barre.faq"), jusqua: app.navigationBars["FAQ"])
        app.toucher(app.elementAcces("barre.mes-demandes"), jusqua: app.elementRetenu("affaires.carte.A-0041"))
        XCTAssertTrue(app.attendreDetailAffaire("A-0041"), "la fiche ouverte au départ, sans clignement vide")
        XCTAssertTrue(app.elementRetenu("affaires.carte.A-0041").apparait(), "sa carte toujours soulignée")
    }

    /// La rubrique de la Communauté et son annonce, de même (#865) : la rotation change la mise, la page
    /// quittée se reconstruit comme au pli.
    @MainActor
    func testLaRubriqueEtSonAnnonceSeRetrouvent() throws {
        let app = lancer("fil")
        let ongletAnnonces = app.elementAcces("communaute.onglet.annonces")
        let annonce = app.elementAcces("annonce.21")
        app.toucher(app.elementAcces("barre.communaute"), jusqua: ongletAnnonces)
        app.toucher(ongletAnnonces, jusqua: annonce)
        app.toucher(annonce, jusqua: app.elementAcces("annonce.contact"))

        app.toucher(app.elementAcces("barre.faq"), jusqua: app.navigationBars["FAQ"])
        app.toucher(app.elementAcces("barre.communaute"), jusqua: app.elementRetenu("communaute.onglet.annonces"))
        XCTAssertTrue(app.elementAcces("annonce.contact").apparait(), "l'annonce ouverte au départ")
        XCTAssertTrue(app.elementRetenu("annonce.21").apparait(), "sa rangée toujours soulignée")
        capture("communaute-retrouvee", app)
    }

    @MainActor
    func testLeFilGardeSaListeAuToucherDUneCarte() throws {
        let app = lancer("fil")
        let affaire = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(app.ouvrirAffaire(affaire, numero: "A-0041"))
        XCTAssertTrue(affaire.exists, "le fil reste à côté")
        XCTAssertTrue(app.navigationBars["Fil d'activité"].exists, "le fil garde son titre")
        XCTAssertTrue(app.elementRetenu("fil.ticket_ouvert:41").apparait())
        capture("fil-liste-et-fiche", app)

        // La question, en tête de fiche : les résultats provisoires passent au-dessus du vote (#257).
        app.toucher(app.buttons["fil.sondage_ouvert:3"], jusqua: app.elementAcces("sondage.question"))
        XCTAssertTrue(app.elementAcces("affaire.numero").disparait(), "le sondage remplace l'affaire")
        XCTAssertTrue(affaire.exists)
    }

    /// La Résidence : le syndic de la Fiche ouvre l'annuaire à côté, la Fiche reste.
    @MainActor
    func testLeSyndicSOuvreACoteDeLaFicheDeLaResidence() throws {
        let app = lancer("fil")
        let syndic = app.elementAcces("residence.syndic")
        app.toucher(app.elementAcces("barre.residence"), jusqua: syndic)
        let appeler = app.elementAcces("annuaire.appeler")
        app.toucher(syndic, jusqua: appeler)
        XCTAssertTrue(appeler.apparait(), "l'annuaire du syndic dans la colonne")
        XCTAssertTrue(app.staticTexts["AA0-000-000"].exists, "la Fiche reste à côté")
        XCTAssertGreaterThan(appeler.frame.minX, syndic.frame.maxX, "à droite de la Fiche")
        XCTAssertTrue(app.elementRetenu("residence.syndic").apparait(), "le syndic est souligné")
        XCTAssertEqual(
            app.buttons.matching(identifier: "pastille.residence").count, 1,
            "la pastille de la page, pas une seconde pour la fiche")
        capture("residence-liste-et-fiche", app)

        // Un autre onglet : la fiche d'à côté n'est plus la sienne.
        // L'onglet change, la fiche se vide. Trouvé par son libellé : nommé `onglet…`, pour que
        // scripts/touchers_onglets.py le lise comme un onglet (#334).
        let ongletCarnet = app.buttons["Carnet d’entretien"]
        app.toucher(ongletCarnet, jusqua: app.staticTexts["Aucune sélection"])
    }

    /// Une rangée de `List` (les annonces) : l'annonce à côté, la liste gardée.
    @MainActor
    func testUneAnnonceSOuvreACoteDeSaListe() throws {
        let app = lancer("fil")
        let ongletAnnonces = app.elementAcces("communaute.onglet.annonces")
        app.toucher(app.elementAcces("barre.communaute"), jusqua: ongletAnnonces)
        let annonce = app.elementAcces("annonce.21")
        app.toucher(ongletAnnonces, jusqua: annonce)
        let contact = app.elementAcces("annonce.contact")
        app.toucher(annonce, jusqua: contact)
        XCTAssertTrue(contact.apparait(), "l'annonce dans la colonne")
        XCTAssertTrue(annonce.exists, "la liste reste à côté")
        XCTAssertGreaterThan(contact.frame.minX, annonce.frame.maxX, "à droite de la liste")
        XCTAssertTrue(app.elementRetenu("annonce.21").apparait(), "sa rangée est soulignée")
        // Le titre en tête, iOS 26 retirait l'action de gauche : elle passe à droite (#223).
        XCTAssertTrue(app.elementAcces("communaute.creer").apparait(), "« Créer » reste dans la barre")
        capture("annonces-liste-et-fiche", app)
    }

    /// Un document à côté du fil porte son titre en tête : la colonne de fiche n'a pas de
    /// barre à elle, et l'aperçu du système n'en montre aucun (#223).
    @MainActor
    func testUnDocumentACoteDuFilPorteSonTitre() throws {
        let app = lancer("fil")
        let document = app.buttons["fil.document:7"]
        app.toucher(document, jusqua: app.elementAcces("document.titre"))
        XCTAssertTrue(app.elementAcces("document.titre").apparait(), "le titre en tête de la colonne")
        XCTAssertTrue(document.exists, "le fil reste à côté")
        capture("fil-document-a-cote", app)
    }

    /// En portrait, trois colonnes étaient illisibles : la liste prend la page, la fiche
    /// passe par-dessus — son numéro au titre de la barre, comme sur l'iPhone — et le
    /// retour rend la liste. La barre latérale reste à côté.
    @MainActor
    func testEnPortraitLaFicheSOuvreParDessusLaListe() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = lancer("affaires")
        let carte = app.elementAcces("affaires.carte.A-0041")
        app.toucher(app.elementAcces("barre.mes-demandes"), jusqua: carte)
        XCTAssertTrue(carte.apparait())
        XCTAssertFalse(app.staticTexts["Aucune sélection"].exists, "pas de colonne de fiche en portrait")
        XCTAssertTrue(app.elementAcces("barre.faq").exists, "la barre latérale reste à côté")
        // Grand titre, aucune colonne ouverte : le « + » reste dans la barre (`ActionDeMenu`, #223).
        XCTAssertTrue(app.elementAcces("affaires.nouvelle").exists, "le « + » reste visible en portrait")
        capture("affaires-portrait-liste", app)

        app.toucher(carte, jusqua: app.navigationBars["A-0041"])
        XCTAssertTrue(app.navigationBars["A-0041"].apparait(), "la fiche poussée, son numéro en barre")
        XCTAssertTrue(app.elementAcces("affaire.partager").apparait())
        XCTAssertFalse(app.elementAcces("affaires.carte.A-0040").exists, "la liste est sous la fiche")
        capture("affaires-portrait-fiche", app)

        app.toucher(app.navigationBars["A-0041"].buttons.firstMatch, jusqua: app.elementAcces("affaires.carte.A-0040"))
        XCTAssertTrue(app.elementAcces("affaires.carte.A-0040").apparait(), "le retour rend la liste")
    }

    /// Tourner l'iPad sous une saisie (#860) : la fiche changeait de place — à côté en paysage,
    /// par-dessus en portrait — et la feuille partait avec ce qu'on y avait écrit. La mise attend
    /// que la feuille se ferme, puis elle s'applique.
    @MainActor
    func testTournerLIPadGardeLaFeuilleEtSaSaisie() throws {
        let app = lancer("affaires")
        app.toucher(app.elementAcces("barre.mes-demandes"), jusqua: app.elementAcces("affaires.carte.A-0041"))
        XCTAssertTrue(app.ouvrirAffaire(app.elementAcces("affaires.carte.A-0041"), numero: "A-0041"))
        let texte = app.elementAcces("suite.texte")
        app.toucher(app.elementAcces("affaire.suite"), jusqua: texte)
        app.saisir("Relance faite.", dans: texte)

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(texte.apparait(), "la feuille reste ouverte")
        XCTAssertEqual(texte.value as? String, "Relance faite.", "et ce qu'on y a écrit")
        capture("suite-apres-rotation", app)

        // La feuille fermée, la mise du portrait s'applique : la fiche passe par-dessus la liste.
        app.toucher(app.libelleAcces("Annuler"), jusqua: app.navigationBars["A-0041"])
        XCTAssertTrue(app.navigationBars["A-0041"].apparait(), "le portrait, une fois la feuille fermée")
    }

    /// Une réponse écrite DANS la page, sans feuille (#863) : la fiche change de place à la rotation et se
    /// reconstruit ; ce qu'on y avait écrit reste.
    @MainActor
    func testTournerLIPadGardeLaReponseEcriteDansLaPage() throws {
        let app = lancer("fil")
        let annonce = app.elementAcces("annonce.21")
        app.toucher(app.elementAcces("barre.communaute"), jusqua: app.elementAcces("communaute.onglet.annonces"))
        app.toucherLOnglet(app.elementAcces("communaute.onglet.annonces"), jusqua: annonce)
        let saisie = app.elementAcces("reponses.saisie")
        app.toucher(annonce, jusqua: app.elementAcces("annonce.contact"))
        XCTAssertTrue(app.amener(saisie))
        app.saisir("Toujours disponible ?", dans: saisie)

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(saisie.apparait(), "la fiche reste, par-dessus la liste")
        XCTAssertEqual(saisie.value as? String, "Toujours disponible ?", "et ce qu'on y a écrit")
    }

    /// Le fil en portrait : la carte touchée ouvre sa fiche par-dessus le fil, et le clavier
    /// d'une feuille ne fait pas passer le portrait pour un paysage — la fiche reste poussée.
    @MainActor
    func testEnPortraitLeFilPousseSaFiche() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = lancer("fil", compte: "resident")
        let affaire = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(affaire.apparait())
        capture("fil-portrait", app)
        // Touchée sans effet le 24/12/2026 (#788) : la fiche jamais poussée, 30 s d'attente.
        app.toucher(affaire, jusqua: app.navigationBars["A-0041"])
        XCTAssertTrue(app.navigationBars["A-0041"].apparait(), "la fiche poussée par-dessus le fil")
        XCTAssertFalse(affaire.exists, "le fil est sous la fiche")

        let texte = app.elementAcces("repondre.texte")
        app.toucher(app.elementAcces("affaire.repondre"), jusqua: texte)
        app.saisirAuFocus("Merci.", dans: texte)
        app.toucher(app.elementAcces("repondre.envoyer"))
        XCTAssertTrue(app.elementAcces("affaire.repondre").apparait(), "la feuille se referme sur la fiche")
        XCTAssertTrue(app.navigationBars["A-0041"].exists, "la fiche est restée poussée")
    }
}
