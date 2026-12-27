// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Masquer ce que publie un résident (#286), contre l'API simulée, qui sert le contrat du
/// plancher (les masquages y sont depuis v3.121.2, #313) : le geste se pose depuis une suite
/// d'affaire, se confirme, et se défait dans le Profil. Un geste se prouve par l'état qui
/// reste, jamais par l'avis seul.
@MainActor
final class ModerationUITests: XCTestCase {
    private let porte = ["-compte", "resident"]

    /// La réponse du syndic, sur l'affaire 41 : « ⋯ » offre de la signaler et de masquer son
    /// auteur ; la confirmation dit ce qui disparaît, et l'avis le confirme.
    func testUneSuiteDUnAutreSeSignaleEtSonAuteurSeMasque() throws {
        let app = LancementCaptures.lancer(arguments: porte)
        let carte = app.elementAcces("fil.ticket_ouvert:41")
        XCTAssertTrue(carte.apparait())
        XCTAssertTrue(app.ouvrirAffaire(carte, numero: "A-0041"))

        // Au-dessus du bandeau du bas (Partager y est offert à tous) : passé sous lui, le « ⋯ »
        // recevait le toucher sur le bandeau (rouge en CI, iOS 26.5) — l'aide de #307.
        let gestes = app.elementAcces("historique.gestes.3")
        let bandeau = app.elementAcces("affaire.partager")
        XCTAssertTrue(app.amener(gestes, auDessusDe: bandeau), "la réponse du syndic offre ses gestes")
        app.toucher(gestes)
        XCTAssertTrue(app.elementAcces("historique.geste.signaler").apparait(), "« Signaler cette suite »")
        let masquer = app.elementAcces("historique.geste.masquer")
        XCTAssertTrue(masquer.exists, "« Masquer ce que publie Le syndic »")
        LancementCaptures.capturer("moderation-1-gestes-d-une-suite")
        app.toucher(masquer)

        XCTAssertTrue(app.elementAcces("Masquer ce que publie Le syndic ?").apparait(), "la question du site")
        app.toucher(app.elementAcces("masquage.confirmer"))
        XCTAssertTrue(app.elementAcces("Ce que publie Le syndic est masqué pour vous").apparait())
    }

    /// Profil › Ce que j'affiche : un résident n'a pas la case courriel « Des autres bâtiments » (#831).
    func testUnResidentNaPasLaCaseCourrielDesAutresBatiments() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "resident"])
        app.ouvrirLeProfil()
        let entree = app.elementAcces("Ce que j'affiche")
        Attente.repeter(auPlus: 8, tantQue: entree.sonde() == false) { app.swipeUp() }
        app.toucher(entree, jusqua: app.elementAcces("preferences.mon_batiment_mail"))
        let cloche = app.elementAcces("preferences.autres_batiments_app")
        Attente.repeter(auPlus: 8, tantQue: cloche.sonde() == false) { app.swipeUp() }
        XCTAssertTrue(cloche.exists, "la cloche garde ses deux cases")
        XCTAssertFalse(app.elementAcces("preferences.autres_batiments_mail").exists)
        LancementCaptures.capturer("preferences-resident")
    }

    /// Profil › Votre arrivée ou votre achat (#837) : la personne répond, relit, puis efface tout.
    func testUnResidentDitSonAchatPuisEffaceSesReponses() throws {
        let app = LancementCaptures.lancer(arguments: porte + ["-contrat", "4.28.0"])
        app.ouvrirLeProfil()
        let repondre = app.elementAcces("profil.arrivee.repondre")
        XCTAssertTrue(app.amener(repondre, essais: 30), "la section, sous les informations personnelles")
        XCTAssertTrue(app.elementAcces("profil.arrivee.invitation").exists, "rien n'est encore répondu")
        LancementCaptures.capturer("arrivee-1-profil-invitation")

        let achat = app.elementAcces("arrivee.achat.oui")
        app.toucher(repondre, jusqua: achat)
        XCTAssertFalse(app.elementAcces("arrivee.bien.cave").exists, "une question suit la réponse d'avant")
        app.retenir(achat)
        let cave = app.elementAcces("arrivee.bien.cave")
        XCTAssertTrue(app.amener(cave, essais: 20), "les biens concernés")
        app.retenir(cave)
        // Sur iPad, la feuille est plus basse : le champ que la case ouvre se crée sous son bord.
        XCTAssertTrue(app.amener(app.elementAcces("arrivee.numero.cave"), essais: 20), "son numéro")
        LancementCaptures.capturer("arrivee-2-profil-questions")
        app.toucher(app.elementAcces("arrivee.enregistrer"))

        let effacer = app.elementAcces("profil.arrivee.effacer")
        XCTAssertTrue(app.libelleAcces("Réponses enregistrées").apparait())
        app.toucher(app.descendants(matching: .any)["OK"].firstMatch)
        XCTAssertTrue(app.amener(effacer, essais: 30), "les réponses se relisent")
        LancementCaptures.capturer("arrivee-3-profil-reponses")
        app.toucher(effacer, jusqua: app.libelleAcces("Le conseil syndical ne les lira plus."))
        app.toucher(app.elementAcces("profil.arrivee.effacer.confirmer"))
        XCTAssertTrue(app.libelleAcces("Réponses effacées").apparait())
    }

    /// Une résidence plus ancienne ne sert pas la déclaration : le profil s'ouvre sans la section (#837).
    func testUneResidenceAnterieureNeDemandeRienDeLArrivee() throws {
        let app = LancementCaptures.lancer(arguments: porte)
        app.ouvrirLeProfil()
        XCTAssertTrue(app.amener(app.elementAcces("profil.masquees"), essais: 40), "le profil, lu jusque-là")
        XCTAssertFalse(app.elementAcces("profil.arrivee.repondre").exists)
    }

    /// Profil › Personnes masquées : la liste servie, puis « Ne plus masquer » la retire.
    func testLeProfilListeLesPersonnesMasqueesEtLesDemasque() throws {
        let app = LancementCaptures.lancer(arguments: porte)
        app.ouvrirLeProfil()
        // Sous « Ce que j'affiche », plus bas que l'écran : une liste ne crée ses rangées
        // qu'en approchant, on la fait défiler jusqu'à elle.
        let entree = app.elementAcces("profil.masquees")
        Attente.repeter(auPlus: 8, tantQue: entree.sonde() == false) { app.swipeUp() }
        XCTAssertTrue(entree.exists, "l'entrée, le compte lu")
        app.toucher(entree)

        let ligne = app.elementAcces("masque.31")
        XCTAssertTrue(ligne.apparait(), "la personne masquée, servie")
        LancementCaptures.capturer("moderation-2-personnes-masquees")
        app.toucher(app.elementAcces("masque.31.demasquer"))
        XCTAssertTrue(ligne.disparait(), "elle quitte la liste")
        XCTAssertTrue(app.elementAcces("Personne n’est masqué").apparait(), "la liste vide le dit")
    }
}
