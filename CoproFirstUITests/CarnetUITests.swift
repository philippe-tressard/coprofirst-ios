// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le carnet de l'iPhone pliable ouvert (#119) : les intercalaires sur la tranche droite, à
/// la place de la barre du bas. Joué en classe régulière, la charnière fixée par
/// `-posture deplie` : un simulateur iPad sert au poste comme en CI — l'échantillon iPad du job
/// « Échantillons » (#350) —, qui n'a ni iOS 27.1 ni l'iPhone Duo. Sur l'iPhone Duo déplié, la
/// vraie charnière se lit, au poste seulement.
///
/// La semaine du Fil (#277) et le sommaire de la résidence (#278) s'y jouent aussi.
///
/// Sautés sur iPhone (classe compacte) : le test choisit son appareil, l'app, elle, ne lit
/// que la classe de taille et la charnière (`PresentationNavigation.pour`).
final class CarnetUITests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "le carnet : classe régulière")
    }

    private func lancer(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-api-simulee", "-ecran", "fil", "-posture", "deplie"] + arguments
        app.launch()
        return app
    }

    private func intercalaire(_ id: String, dans app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "carnet.\(id)").firstMatch
    }

    /// Toutes les pages en intercalaires, dans l'ordre réglé, sans « Plus » ni barre latérale ;
    /// un toucher ouvre la page, et l'intercalaire ouvert se dit retenu.
    @MainActor
    func testLesIntercalairesOuvrentToutesLesPages() throws {
        let app = lancer()
        let ids = ["tableau-de-bord", "residence", "mes-demandes", "mon-lot", "annuaire", "faq", "profil", "a-propos"]
        for id in ids {
            XCTAssertTrue(intercalaire(id, dans: app).apparait(), "« \(id) » en intercalaire")
        }
        let barre = app.descendants(matching: .any).matching(identifier: "barre.faq").firstMatch
        XCTAssertFalse(barre.sonde(), "pas de barre latérale : le carnet la remplace")
        XCTAssertEqual(intercalaire("mon-lot", dans: app).label, "Accès", "le libellé de la barre, écrit une fois")

        app.toucher(intercalaire("faq", dans: app))
        XCTAssertTrue(app.navigationBars["FAQ"].apparait(), "une page d'au-delà de la barre du bas, d'un toucher")
        XCTAssertTrue(app.elementRetenu("carnet.faq").apparait(), "l'intercalaire ouvert est retenu")

        app.toucher(intercalaire("profil", dans: app))
        XCTAssertTrue(app.navigationBars["Profil"].apparait())
        XCTAssertTrue(app.buttons["pastille.residence"].apparait(), "« où suis-je » sur chaque page du carnet")
    }

    /// Le Fil, une journée par double page : la veille et le lendemain se tournent, la carte
    /// choisie s'ouvre sur la page de droite. Aujourd'hui, pas de lendemain.
    @MainActor
    func testLeFilSeLitUneJourneeParDoublePage() throws {
        let app = lancer()
        let veille = app.elementAcces("carnet.veille")
        XCTAssertTrue(veille.apparait(), "le pied de page du jour")
        let lendemainInactif = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == false", "carnet.lendemain")).firstMatch
        XCTAssertTrue(lendemainInactif.apparait(), "aujourd'hui : pas de lendemain")
        let duJour = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(duJour.apparait(), "les cartes du jour")

        app.toucher(veille)
        let dHier = app.buttons["fil.sondage_ouvert:3"]
        XCTAssertTrue(dHier.apparait(), "la veille : ses cartes")
        XCTAssertTrue(duJour.disparait(), "une journée à la fois")
        app.toucher(dHier, jusqua: app.elementAcces("sondage.option.1"))
        XCTAssertTrue(app.elementAcces("sondage.option.1").apparait(), "la fiche sur la page de droite")

        app.toucher(app.elementAcces("carnet.lendemain"))
        XCTAssertTrue(duJour.apparait(), "le lendemain ramène aujourd'hui")
    }

    /// Un élément sans écran à lui (un point du conseil : `CibleDuFil.resume`) s'ouvre sur la page
    /// de droite, comme un dossier : en feuille, il couvrait les deux pages, la droite toujours sur
    /// « Aucune sélection » (#857). Demandé par `-ouvrir` puis au toucher, après un autre.
    @MainActor
    func testUnResumeSOuvreSurLaPageDeDroite() throws {
        let app = lancer("-ouvrir", "point_conseil:2")
        let resume = app.elementAcces("resume")
        let point = app.buttons["fil.point_conseil:2"]
        XCTAssertTrue(resume.apparait(), "le résumé demandé")
        XCTAssertTrue(app.elementRetenu("fil.point_conseil:2").apparait(), "sa carte soulignée : une fiche")
        XCTAssertGreaterThanOrEqual(
            try resume.snapshot().frame.minX, try point.snapshot().frame.maxX, "à droite de la page du jour")

        app.toucher(app.elementAcces("carnet.lendemain"))
        app.toucher(app.buttons["fil.sondage_ouvert:3"], jusqua: app.elementAcces("sondage.question"))
        XCTAssertTrue(resume.disparait(), "le sondage remplace le résumé")
        app.toucher(app.elementAcces("carnet.veille"))
        app.toucher(point, jusqua: resume)
        XCTAssertTrue(app.elementAcces("sondage.question").disparait(), "et le résumé, le sondage")
    }

    /// Un élément demandé au lancement (une notification touchée, `-ouvrir`) s'ouvre sur la
    /// page de son jour, même quand le carnet reconstruit le Fil au lancement : la charnière
    /// arrive après le premier écran (#119).
    @MainActor
    func testUnElementDemandeAuLancementSOuvreSurLaPageDeSonJour() throws {
        verifierLElementDemande(lancer("-ouvrir", "sondage_ouvert:3", "-journal-fil"))
    }

    /// La même demande, la charnière lue APRÈS le Fil chargé (`-charniere-tardive`) : la
    /// barre latérale sert la demande, puis le carnet reconstruit le Fil — l'élément doit
    /// le suivre. Un runner lent faisait cette course au hasard (#350).
    @MainActor
    func testUnElementDemandeAvantLaCharniereSuitLeCarnet() throws {
        verifierLElementDemande(lancer("-ouvrir", "sondage_ouvert:3", "-charniere-tardive", "-journal-fil"))
    }

    @MainActor
    private func verifierLElementDemande(_ app: XCUIApplication) {
        // Rouge en CI sur iPad (Xcode 26.6), vert au poste (Xcode 27.2) même en iOS 26.5 : l'arbre
        // dit ce que l'écran montrait (#350).
        XCTAssertTrue(
            app.elementAcces("sondage.option.1").apparait(),
            "la fiche demandée, à droite — journal du Fil (#350) : \(app.elementAcces("journal.fil").label)"
                + " — arbre à l'échec :\n\(app.debugDescription)")
        XCTAssertTrue(app.buttons["fil.sondage_ouvert:3"].apparait(), "la page de son jour, à gauche")
        let lendemain = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND isEnabled == true", "carnet.lendemain")).firstMatch
        XCTAssertTrue(lendemain.apparait(), "la veille d'aujourd'hui : le lendemain se tourne")
        // Le garde-fou de l'instrumentation : un journal muet laisserait le prochain rouge sans
        // réponse (#350).
        let journal = app.elementAcces("journal.fil").label
        XCTAssertTrue(
            journal.contains("consomme sondage_ouvert:3"), "le journal du Fil note la demande servie : \(journal)")
    }

    /// La semaine (#277) : PINCER la page du jour l'ouvre sur toute la double page, chaque
    /// carte à son jour ; ÉCARTER les doigts sur un jour ramène sa page ; une carte touchée
    /// dans la semaine s'ouvre sur la page de son jour.
    @MainActor
    func testPincerOuvreLaSemaineEtEcarterRameneAuJour() throws {
        let app = lancer()
        XCTAssertTrue(app.elementAcces("carnet.jour").apparait(), "la page du jour")
        pincerLaPageDuJour(app)

        let semaine = app.elementAcces("carnet.semaine")
        XCTAssertTrue(semaine.apparait(), "pincer : la semaine")
        let aujourdhui = app.elementAcces("carnet.semaine.\(Self.aujourdhuiISO)")
        XCTAssertTrue(aujourdhui.apparait(), "aujourd'hui, dans sa semaine")
        let duJour = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(duJour.apparait(), "les cartes, à leur jour")
        XCTAssertTrue(app.elementAcces("carnet.semaine.precedente").apparait(), "le pied de page de la semaine")
        XCTAssertTrue(app.elementAcces("carnet.veille").disparait(), "plus de page du jour")

        aujourdhui.pinch(withScale: 2.5, velocity: 1)
        XCTAssertTrue(app.elementAcces("carnet.veille").apparait(), "écarter : la page du jour")
        XCTAssertTrue(semaine.disparait())

        pincerLaPageDuJour(app)
        XCTAssertTrue(semaine.apparait(), "la semaine, de nouveau")
        app.toucher(duJour, jusqua: app.elementAcces("carnet.veille"))
        XCTAssertTrue(app.elementAcces("carnet.veille").apparait(), "une carte touchée : la page de son jour")
        XCTAssertTrue(semaine.disparait())
    }

    /// Pincer la page du jour par sa première carte d'aujourd'hui, entière sous la barre : le
    /// geste est posé sur le défilement de la page, qu'un grand titre fait courir SOUS la barre
    /// — pincé par son cadre, XCUITest partait sur le logement de la barre (#695).
    @MainActor
    private func pincerLaPageDuJour(_ app: XCUIApplication) {
        let carte = app.elementAcces("fil.ticket_ouvert:41")
        XCTAssertTrue(carte.apparait(), "une carte du jour, à pincer")
        carte.pinch(withScale: 0.4, velocity: -1)
    }

    /// Le jour d'aujourd'hui tel que l'app l'écrit (`jourISO`, à Paris) et tel qu'elle prend sa
    /// semaine (`Chronologie.calendrier`, à Paris depuis #522).
    private static var aujourdhuiISO: String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "Europe/Paris")
        format.dateFormat = "yyyy-MM-dd"
        return format.string(from: .now)
    }

    /// Ma résidence (#278) : le sommaire à gauche — les rubriques de la Fiche, puis le
    /// Carnet d'entretien et le Règlement —, la page choisie à droite. La première s'ouvre
    /// d'elle-même ; les onglets disparaissent, le sommaire les remplace.
    @MainActor
    func testLesDocumentsDeLaResidenceEnDoublePage() throws {
        let app = lancer()
        app.toucher(intercalaire("residence", dans: app))
        XCTAssertTrue(app.elementAcces("residence.sommaire.rubrique.identite").apparait(), "le sommaire, à gauche")
        XCTAssertTrue(app.elementRetenu("residence.sommaire.rubrique.identite").apparait(), "la première page, ouverte")
        XCTAssertTrue(app.staticTexts["AA0-000-000"].apparait(), "la Fiche, à droite")
        XCTAssertFalse(app.elementAcces("residence.onglets").sonde(), "pas d'onglets : le sommaire")

        // Le carnet d'entretien.
        app.toucher(
            app.elementAcces("residence.sommaire.onglet.carnet"), jusqua: app.elementAcces("carnet.bandeau.chaufferie"))
        app.deplier(app.elementAcces("carnet.bandeau.chaufferie"))
        XCTAssertTrue(app.staticTexts["Révision annuelle de la chaudière"].apparait(), "ses entrées, sous l'équipement")
        XCTAssertTrue(app.elementRetenu("residence.sommaire.onglet.carnet").apparait())

        // Le Règlement et ses questions.
        app.toucher(
            app.elementAcces("residence.sommaire.onglet.reglement"),
            jusqua: app.staticTexts["Puis-je installer une climatisation sur mon balcon ?"])
        XCTAssertTrue(app.elementAcces("residence.sommaire.rubrique.plans").exists, "le sommaire reste")
    }

    /// L'onglet ouvert avant la charnière reste ouvert au carnet (#865) : le sommaire le reprend, au
    /// lieu d'ouvrir sa première rubrique.
    @MainActor
    func testLOngletDeLaResidenceSuitLeCarnet() throws {
        let app = lancer("-push-touchee", "/residence/carnet", "-charniere-tardive")
        XCTAssertTrue(
            app.elementRetenu("residence.sommaire.onglet.carnet").apparait(), "le Carnet d'entretien, au sommaire")
        XCTAssertTrue(app.elementAcces("carnet.bandeau.chaufferie").apparait(), "sa page, à droite")
    }

    /// Un lien vers un rapport (#936) ouvre sa rubrique au sommaire, sans bandeau à déplier.
    @MainActor
    func testUnLienOuvreLaRubriqueAuSommaire() throws {
        let app = lancer("-lien", "https://tilleuls.example.com/residence#diag-5")
        XCTAssertTrue(app.elementRetenu("residence.sommaire.rubrique.diagnostics").apparait(), "sa page, au sommaire")
        XCTAssertTrue(app.libelleAcces("DTG — rapport final").apparait(), "le rapport, à droite")
        XCTAssertFalse(app.elementAcces("residence.bandeau.diagnostics").exists, "la page est déjà la rubrique")
    }

    /// La fiche d'une étiquette scannée (#926), ouverte avant la charnière, reste dépliée au carnet.
    @MainActor
    func testLaFicheDUneEtiquetteSuitLeCarnet() throws {
        let app = lancer("-lien", "https://tilleuls.example.com/espace-cs/materiel#objet-3", "-charniere-tardive")
        XCTAssertTrue(intercalaire("espace-cs", dans: app).apparait(), "le carnet, la charnière lue")
        XCTAssertTrue(app.elementAcces("materiel.objet.3.corriger").apparait(), "dépliée : ses gestes sont là")
    }

    /// Une page renommée par l'administration garde son nom sur la tranche aussi.
    @MainActor
    func testUnePageRenommeeGardeSonNomSurLaTranche() throws {
        let app = lancer("-page-renommee")
        let page = intercalaire("mon-lot", dans: app)
        XCTAssertTrue(page.apparait())
        XCTAssertEqual(page.label, "Clés et badges")
    }
}
