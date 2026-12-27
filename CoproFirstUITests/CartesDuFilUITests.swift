// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Chaque carte du fil s'ouvre, contre l'API simulée — par le lancement commun, qui rend
/// durable l'avis d'un geste (`-avis-durable`) : lancé à part, il repartait après ses 4 s
/// avant que le runner le lise, l'avis « Affaire archivée » pourtant affiché (#527).
final class CartesDuFilUITests: XCTestCase {
    @MainActor
    private func lancer(_ arguments: [String] = []) -> XCUIApplication {
        LancementCaptures.lancer(ecran: "fil", arguments: arguments)
    }

    /// « Répondre » est le geste d'un résident : le conseil suit l'affaire par la Suite.
    @MainActor
    func testUneAffaireSOuvreEtSeRepond() throws {
        let app = lancer(["-compte", "resident"])
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        // La carte de l'Historique se lit d'un bloc (VoiceOver) : on cherche dans son libellé.
        let changement = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Ouvert →\u{00A0}Chez le syndic")).firstMatch
        XCTAssertTrue(changement.exists)

        // Le bandeau d'un résident : le lien et la réponse, rien de ce que fait le conseil.
        XCTAssertTrue(app.elementAcces("affaire.partager").exists)
        XCTAssertFalse(app.elementAcces("affaire.suite").exists)
        XCTAssertFalse(app.elementAcces("affaire.archiver").exists)
        // Le fil des messages, sous l'Historique : la note interne du conseil n'y est pas.
        XCTAssertTrue(app.elementAcces("affaire.message.502").exists)
        XCTAssertFalse(app.elementAcces("affaire.message.503").exists, "une note interne est au conseil seul")
        // « Le mien » et le nom de l'auteur sont SERVIS (`est_auteur`, `auteur_nom`, #138).
        let bulle = { (id: Int, texte: String) in
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "affaire.message.\(id)", texte))
                .firstMatch.exists
        }
        XCTAssertTrue(bulle(501, "Vous"), "est_auteur servi : la bulle du compte")
        XCTAssertTrue(bulle(502, "Le conseil syndical"), "auteur_nom servi")
        let texte = app.elementAcces("repondre.texte")
        app.toucher(app.elementAcces("affaire.repondre"), jusqua: texte)
        app.saisirAuFocus("Merci, je contourne la zone.", dans: texte)
        app.toucher(app.elementAcces("repondre.envoyer"))
        XCTAssertTrue(app.elementAcces("affaire.repondre").apparait(), "la feuille se referme")
        // La réponse est un MESSAGE (comme sur le site), pas une suite de l'Historique.
        let message = app.descendants(matching: .any)
            .matching(
                NSPredicate(
                    format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "affaire.message.",
                    "Merci, je contourne la zone.")
            ).firstMatch
        XCTAssertTrue(message.apparait(), "la réponse rejoint le fil des messages")
    }

    /// L'auteur d'une affaire engagée garde le crayon (`peut_corriger`, #127), comme sur le
    /// site : la feuille s'ouvre, son contenu se montre sans se modifier.
    @MainActor
    func testLAuteurDUneAffaireEngageeGardeLeCrayon() throws {
        let app = lancer(["-compte", "resident"])
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        app.ouvrirModificationAffaire()
        XCTAssertTrue(app.elementAcces("modifier.contenuFige").apparait())
        let titreFige = NSPredicate(format: "identifier == %@ AND isEnabled == false", "modifier.titre")
        // Un `Form` ne crée pas ses lignes hors de l'écran : sur iPad, la feuille de formulaire
        // range le titre sous les catégories — il s'amène avant de se lire.
        XCTAssertTrue(
            app.amener(app.descendants(matching: .any).matching(titreFige).firstMatch, pourLire: true),
            "le titre ne se modifie plus")
    }

    /// Le conseil syndical : 🔗 · 🔄 · options · 📦, sans « Répondre » ; une Suite qui
    /// change l'état rejoint l'Historique, l'archivage retire 📦.
    @MainActor
    func testLeConseilSuitEtArchiveDepuisLeBandeau() throws {
        let app = lancer()
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        let suite = app.elementAcces("affaire.suite")
        XCTAssertTrue(suite.exists)
        XCTAssertTrue(app.elementAcces("affaire.options").exists)
        XCTAssertFalse(app.elementAcces("affaire.repondre").exists, "le conseil ne répond pas, il suit")
        XCTAssertTrue(app.elementAcces("affaire.message.503").exists, "la note interne, au conseil")

        let texte = app.elementAcces("suite.texte")
        app.toucher(suite, jusqua: texte)
        app.saisir("Le plombier est passé.", dans: texte)
        app.toucher(app.elementAcces("suite.enregistrer"))
        let ajoutee = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Le plombier est passé.")).firstMatch
        XCTAssertTrue(ajoutee.apparait(), "la suite rejoint l'Historique")

        app.toucher(app.elementAcces("affaire.archiver"))
        let archivee = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Dossier archivé")).firstMatch
        XCTAssertTrue(archivee.apparait())
        // Le garde-fou de `-avis-durable` (#527) : passé les 4 s de l'app, l'avis est toujours là.
        XCTAssertTrue(archivee.demeure(6), "sous -avis-durable, l'avis ne se retire pas")
        XCTAssertFalse(app.elementAcces("affaire.archiver").exists)
    }

    /// ✏️ (#91) : la feuille part de l'affaire servie, n'enregistre qu'un changement, et
    /// l'affaire relue le montre.
    @MainActor
    func testLeConseilModifieLAffaireDepuisLeBandeau() throws {
        let app = lancer()
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        XCTAssertTrue(app.elementAcces("affaire.modifier").exists)
        app.ouvrirModificationAffaire()

        // Les catégories d'abord, en tête de la feuille : sur iPad, le titre est rangé dessous, et
        // l'amener peut faire sortir la catégorie de l'écran — un `Form` ne crée pas ses lignes
        // hors de l'écran, elle cessait d'exister (#304, #372 : échantillon iPad du 24/11).
        XCTAssertTrue(
            app.elementAcces("nouvelle.categorie.sinistre").apparait(), "le conseil peut changer la catégorie")
        let titre = app.textFields["modifier.titre"]
        XCTAssertTrue(app.amener(titre), "le titre du dossier, sous les catégories")
        let enregistrer = app.buttons["modifier.enregistrer"]
        XCTAssertFalse(enregistrer.isEnabled, "rien n'a changé : rien à enregistrer")
        app.saisir(" nord", dans: titre)
        app.toucher(enregistrer)

        let modifiee = app.descendants(matching: .any)
            // Le toucher pose le curseur où il tombe : on cherche le mot, pas sa place.
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Fuite d'eau", "nord"))
            .firstMatch
        XCTAssertTrue(modifiee.apparait(), "le nouveau titre, relu")
    }

    /// Le champ du titre passé sous la barre de la feuille se touche quand même (#499) : un glissé trop long
    /// l'y laissait, et le toucher commun l'éloignait au lieu de le ramener. Glissé ici exprès, au point près.
    @MainActor
    func testLeTitrePasseSousLaBarreDeLaFeuilleSeToucheQuandMeme() throws {
        let app = lancer()
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        app.ouvrirModificationAffaire()
        let titre = app.textFields["modifier.titre"], barre = app.navigationBars["Modifier"]
        XCTAssertTrue(app.amener(titre))
        let fenetre = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        Attente.repeter(auPlus: 6, tantQue: titre.frame.midY >= barre.frame.maxY) {
            // Borné : le doigt part de la feuille, sur l'iPhone aussi, où le titre est au bas de l'écran.
            let ecart = min(titre.frame.midY - barre.frame.maxY + 14, app.frame.height * 0.3)
            let depart = fenetre.withOffset(CGVector(dx: barre.frame.midX, dy: barre.frame.maxY + ecart + 40))
            depart.press(
                forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -ecart)),
                withVelocity: 200, thenHoldForDuration: 0.2)
        }
        app.immobile(titre)
        XCTAssertLessThan(titre.frame.midY, barre.frame.maxY, "le titre est passé sous la barre")
        app.saisir(" nord", dans: titre)
        XCTAssertTrue((titre.value as? String)?.contains("nord") == true, "\(titre.value ?? "")")
    }

    /// ✏️ selon la saisie du compte (#110), comme la Création : A-0041 est un sinistre urgent
    /// (l'urgence y est essentielle). Passée en question, son urgence se range dans « Plus de
    /// détails », qui s'ouvre d'office puisqu'elle porte une valeur ; en Complète, tout reste
    /// à son rang.
    @MainActor
    func testLaModificationSuitLaSaisieDuCompte() throws {
        for (arguments, essentielle) in [([String](), true), (["-saisie", "complete"], false)] {
            let app = lancer(arguments)
            let carte = app.buttons["fil.ticket_ouvert:41"]
            XCTAssertTrue(carte.apparait())
            XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
            app.ouvrirModificationAffaire()

            let mode = app.elementAcces("modifier.modeSaisie")
            XCTAssertTrue(mode.apparait(), "la phrase dit la saisie")
            XCTAssertTrue(mode.label.contains(essentielle ? "Saisie essentielle" : "Saisie complète"), mode.label)
            XCTAssertFalse(app.elementAcces("modifier.plusDeDetails").exists, "l'urgence d'un sinistre est à son rang")

            let question = app.elementAcces("nouvelle.categorie.question")
            XCTAssertTrue(question.apparait())
            // Les vignettes en grille : « Question » peut être sous le pli.
            Attente.repeter(auPlus: 6, tantQue: !question.isHittable) { app.swipeUp() }
            // Sous charge, un toucher se perd : la catégorie restait « sinistre », sans groupe (#282).
            app.toucher(question, jusqua: app.elementRetenu("nouvelle.categorie.question"))
            let groupe = app.elementAcces("modifier.plusDeDetails")
            if essentielle {
                // Un `Form` ne crée pas ses lignes hors de l'écran : sur un petit écran (celui de
                // la CI), le groupe est sous le pli — on défile jusqu'à lui (rouge du wagon #160).
                Attente.repeter(auPlus: 6, tantQue: !groupe.sonde()) { app.swipeUp() }
                XCTAssertTrue(groupe.exists, "l'urgence d'une question se range")
                let urgente = app.elementAcces("modifier.urgente")
                Attente.repeter(auPlus: 6, tantQue: !(urgente.exists && urgente.isHittable)) { app.swipeUp() }
                XCTAssertTrue(urgente.exists, "le groupe s'ouvre d'office : l'urgence porte une valeur")
                LancementCaptures.capturer("modifier-essentielle-plus-de-details")
            } else {
                XCTAssertFalse(groupe.exists, "en Complète, rien ne se range")
            }
            app.terminate()
        }
    }

    /// #98 : un détail servi en 8 s — bien plus que les 5 s qu'attendaient ces tests — se lit
    /// quand même, bandeau compris : on attend le détail chargé, jamais une durée.
    @MainActor
    func testUnDetailLentSAttendJusquASonBandeau() throws {
        let app = lancer(["-delai-detail", "8000"])
        let carte = app.buttons["fil.ticket_ouvert:41"]
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))
        XCTAssertTrue(app.elementAcces("affaire.suite").exists)
        XCTAssertTrue(app.elementAcces("affaire.message.503").exists)
    }

    /// Retour au fil après une fiche : seulement si elle a été POUSSÉE par-dessus (iPhone) ;
    /// à côté du fil (iPad en paysage, #222), le fil reste à portée — le premier bouton de la barre y
    /// serait celui de la barre latérale.
    @MainActor
    private func revenirAuFil(_ app: XCUIApplication) {
        guard !app.ficheACote else { return }
        app.toucher(app.navigationBars.buttons.firstMatch)
    }

    @MainActor
    func testUnSondageUnDocumentEtUnResumeSOuvrent() throws {
        let app = lancer()
        let sondage = app.buttons["fil.sondage_ouvert:3"]
        XCTAssertTrue(sondage.apparait())
        // La question, en tête de fiche : les choix du vote peuvent être sous l'écran, les
        // résultats provisoires au-dessus d'eux (#257), et une liste ne garde que ses rangées visibles.
        app.toucher(sondage, jusqua: app.elementAcces("sondage.question"))
        revenirAuFil(app)

        let document = app.buttons["fil.document:7"]
        XCTAssertTrue(document.apparait())
        // Poussé (iPhone) : son titre à la barre ; à côté du fil (iPad, #222) : sa carte choisie.
        let ouvert =
            app.ficheACote
            ? app.elementRetenu("fil.document:7")
            : app.navigationBars["Procès-verbal de l'assemblée générale"]
        app.toucher(document, jusqua: ouvert)
        revenirAuFil(app)

        let point = app.buttons["fil.point_conseil:2"]
        if !point.isHittable { app.swipeUp() }
        XCTAssertTrue(point.apparait())
        app.toucher(point)
        XCTAssertTrue(
            app.staticTexts["Ordre du jour : ascenseur, ravalement, contrat d'entretien."].apparait())
    }
}
