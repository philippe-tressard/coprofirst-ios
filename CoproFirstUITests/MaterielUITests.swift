// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Matériel & clés (#910, coprofirst#4362), contre l'API simulée au contrat qui le sert
/// (un compte du conseil) : le « Fait quand » du ticket — ajouter une clé, la prendre, la confier,
/// la rendre. Qu'un serveur plus ancien ne montre pas l'onglet : `EspaceCSUITests`.
final class MaterielUITests: XCTestCase {
    @MainActor
    private func ouvrirLeMateriel() -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: ["-contrat", "4.47.0"])
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        // Deuxième onglet de la rangée : il peut être sous le bord au très grand texte (#183).
        app.toucher(app.elementAcces("onglet.materiel"), jusqua: app.elementAcces("materiel.objet.1"), essais: 24)
        return app
    }

    @MainActor
    func testLeConseilAjouteUneClePuisLaPrendLaConfieEtLaRend() throws {
        let app = ouvrirLeMateriel()
        XCTAssertTrue(app.elementAcces("materiel.objet.2.retard").exists, "le retard servi se lit sur la carte")
        LancementCaptures.capturer("cs-materiel-1-liste")

        // Ajouter : un nom et un rangement suffisent, le repère est le suivant de la série.
        let nom = app.elementAcces("materiel.fiche.nom")
        app.toucher(app.elementAcces("materiel.ajouter"), jusqua: nom)
        app.saisirAuFocus("Cave commune", dans: nom)
        app.saisir("Armoire du conseil, crochet 5", dans: app.elementAcces("materiel.fiche.rangement"))
        LancementCaptures.capturer("cs-materiel-2-nouvelle-fiche")
        // La fiche ajoutée (n° 10 du faux serveur) s'ouvre : ses gestes sont là.
        let prendre = app.elementAcces("materiel.objet.10.prendre")
        app.toucher(app.elementAcces("materiel.fiche.enregistrer"), jusqua: prendre)
        XCTAssertTrue(app.libelleAcces("C-04").apparait(), "le repère suivant de la série")

        // Prendre : un appui ; l'exemplaire sorti (n° 101) est le mien, « Je rends » le dit.
        let rendre = app.elementAcces("materiel.objet.10.sortie.101.rendre")
        app.toucher(prendre, jusqua: rendre)
        LancementCaptures.capturer("cs-materiel-3-prise")

        // Confier, de main en main, à une personne sans compte, en garde permanente.
        let exterieur = app.elementAcces("materiel.confier.genre.exterieur")
        app.choisir(
            app.elementAcces("materiel.objet.10.sortie.101.confier"),
            dans: app.elementAcces("materiel.objet.10.sortie.101.plus"), jusqua: exterieur)
        app.retenir(exterieur)
        // Sous les trois pastilles : au très grand texte, le formulaire ne pose un champ qu'à l'écran.
        for (texte, champ) in [("Gardien", "materiel.personne.fonction"), ("Marc Témoin", "materiel.personne.nom")] {
            XCTAssertTrue(app.amener(app.elementAcces(champ), essais: 20), "\(champ), sous « À qui »")
            app.saisir(texte, dans: app.elementAcces(champ))
        }
        let permanent = app.elementAcces("materiel.retour.permanent")
        XCTAssertTrue(app.amener(permanent, essais: 20), "le retour, sous la personne")
        app.basculer(permanent)
        LancementCaptures.capturer("cs-materiel-4-confier")
        // L'exemplaire passe à la sortie suivante (n° 102) : la mienne est rendue.
        let rendu = app.elementAcces("materiel.objet.10.sortie.102.rendre")
        app.toucher(app.elementAcces("materiel.confier.envoyer"), jusqua: rendu)
        XCTAssertTrue(app.libelleAcces("Marc Témoin (Gardien)").apparait(), "qui l'a, et ce qu'il est")
        XCTAssertTrue(rendre.disparait(), "je ne l'ai plus")

        // Rendre : la clé revient à sa place.
        app.toucher(rendu, jusqua: prendre)
        XCTAssertTrue(rendu.disparait(), "plus personne ne l'a")
        LancementCaptures.capturer("cs-materiel-5-rendue")
    }

    /// Un refus dans la feuille s'y lit, et la saisie reste : le repère d'une autre fiche.
    @MainActor
    func testUnRepereDejaPrisSeDitDansLaFeuille() throws {
        let app = ouvrirLeMateriel()
        let nom = app.elementAcces("materiel.fiche.nom")
        app.toucher(app.elementAcces("materiel.ajouter"), jusqua: nom)
        app.saisirAuFocus("Double du toit", dans: nom)
        app.saisir("Armoire du conseil", dans: app.elementAcces("materiel.fiche.rangement"))
        let repere = app.elementAcces("materiel.fiche.repere")
        XCTAssertTrue(app.amener(repere, essais: 20))
        app.saisir("C-01", dans: repere)
        app.toucher(
            app.elementAcces("materiel.fiche.enregistrer"), jusqua: app.libelleAcces("Ce repère est déjà pris"))
        XCTAssertTrue(nom.exists, "la feuille reste, la saisie avec elle")
    }
}
