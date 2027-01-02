// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Espace CS › Matériel & clés (#910, coprofirst#4362), contre l'API simulée au contrat qui le sert
/// (un compte du conseil) : le « Fait quand » du ticket — ajouter une clé, la prendre, la confier,
/// la rendre.
final class MaterielUITests: XCTestCase {
    @MainActor
    private func ouvrirLeMateriel(_ arguments: [String] = []) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        app.ouvrirDansPlus("Espace CS", jusqua: app.elementAcces("onglet.validations"))
        // Rangé sous « Accès & matériel » : sa rubrique s'ouvre d'abord (`toucherLOnglet`, #905).
        let cles = app.elementAcces("materiel.bandeau.cle")
        app.toucherLOnglet(app.elementAcces("onglet.materiel"), jusqua: cles)
        // Un bandeau par type, tous pliés à l'arrivée (#927).
        XCTAssertFalse(app.elementAcces("materiel.objet.1").sonde(), "pliées, les clés ne se montrent pas")
        app.deplier(cles)
        XCTAssertTrue(app.elementAcces("materiel.objet.1").apparait(), "les clés, dans leur bandeau")
        return app
    }

    @MainActor
    func testLeConseilAjouteUneClePuisLaPrendLaConfieEtLaRend() throws {
        let app = ouvrirLeMateriel()
        XCTAssertTrue(app.elementAcces("materiel.objet.2.retard").exists, "le retard servi se lit sur la carte")
        LancementCaptures.capturer("cs-materiel-1-liste")

        // Ajouter, le bandeau replié : la fiche neuve le rouvre. Un nom et un rangement suffisent, le repère est le suivant de la série.
        app.replier(app.elementAcces("materiel.bandeau.cle"))
        let nom = app.elementAcces("materiel.fiche.nom")
        app.toucher(app.elementAcces("materiel.ajouter"), jusqua: nom)
        app.saisirAuFocus("Cave commune", dans: nom)
        app.saisir("Armoire du conseil, crochet 5", dans: app.elementAcces("materiel.fiche.rangement"))
        LancementCaptures.capturer("cs-materiel-2-nouvelle-fiche")
        // La fiche ajoutée (n° 10 du faux serveur) s'ouvre : ses gestes sont là.
        let prendre = app.elementAcces("materiel.objet.10.prendre")
        app.toucher(app.elementAcces("materiel.fiche.enregistrer"), jusqua: prendre)
        XCTAssertTrue(app.libelleAcces("C-10").apparait(), "le repère qui suit le plus grand de la série")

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

    /// Une carte dépliée, deux exemplaires sortis : chaque contrôle a son nom pour VoiceOver (#950) —
    /// quatre « ⋯ » et deux « Rendu » s'y lisaient pareil.
    @MainActor
    func testChaqueControleDUneCarteASonNom() throws {
        let app = ouvrirLeMateriel()
        app.deplier(app.elementAcces("materiel.objet.2"))
        XCTAssertTrue(app.amener(app.elementAcces("materiel.objet.2.fiche"), essais: 20), "le menu de la fiche")
        LancementCaptures.capturer("cs-materiel-8-controles")
        let prefixe = "materiel.objet.2."
        let gestes = ["plus", "corriger", "fiche"] + [21, 22].flatMap { ["sortie.\($0).rendre", "sortie.\($0).plus"] }
        var vus: [String: String] = [:]
        for geste in gestes {
            let controle = app.elementAcces(prefixe + geste)
            XCTAssertTrue(controle.exists, geste)
            if let autre = vus.updateValue(geste, forKey: controle.label) {
                XCTFail("« \(controle.label) » nomme \(autre) et \(geste)")
            }
        }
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

    /// Une fiche d'un type que l'app ne connaît pas (#927, inventé : un serveur plus récent en ajoutera) :
    /// elle ne se prête pas, et se corrige sans que sa quantité, hors des bornes d'une clé, ferme
    /// « Enregistrer ».
    @MainActor
    func testUnTypeInconnuNeSePretePasEtSeCorrige() throws {
        let app = ouvrirLeMateriel(["-materiel-type-inconnu"])
        // Elle a son bandeau, au nom de repli : rien de servi ne disparaît.
        let bandeau = app.elementAcces("materiel.bandeau.autre")
        XCTAssertTrue(app.amener(bandeau, essais: 20), "le bandeau d'un type à voir sur le site")
        // Les clés ouvertes, la page descendue : chaque bandeau qui se voit se lit aussi (VoiceOver).
        for suivant in ["materiel.bandeau.materiel", "materiel.bandeau.consommable", "materiel.archives"] {
            XCTAssertTrue(app.elementAcces(suivant).exists, suivant)
        }
        app.deplier(bandeau)
        let carte = app.elementAcces("materiel.objet.5")
        XCTAssertTrue(app.amener(carte, essais: 20), "la fiche se lit dans son bandeau")
        XCTAssertFalse(app.elementAcces("materiel.objet.5.prendre").sonde(), "repliée : pas de « Je prends »")

        // Dépliée : « Vu » et « Corriger », ni prêt, ni menu d'« Introuvable », ni « Qui l'a eu ».
        let corriger = app.elementAcces("materiel.objet.5.corriger")
        app.deplier(carte)
        XCTAssertTrue(app.amener(corriger, essais: 20), "la fiche, sous la place")
        XCTAssertTrue(app.elementAcces("materiel.objet.5.vu").exists, "la tournée vaut pour tout ce qui se range")
        for absent in ["prendre", "confier", "plus", "historique"] {
            XCTAssertFalse(app.elementAcces("materiel.objet.5.\(absent)").sonde(), absent)
        }

        // Corriger : la quantité (150) se lit sans sélecteur, et une note s'enregistre.
        let nom = app.elementAcces("materiel.fiche.nom")
        app.toucher(corriger, jusqua: nom)
        let lue = app.elementAcces("materiel.fiche.quantite.lue")
        XCTAssertTrue(app.amener(lue, essais: 20), "la quantité, sous le rangement")
        XCTAssertFalse(app.elementAcces("materiel.fiche.quantite").sonde(), "aucun sélecteur borné à 99")
        let note = app.elementAcces("materiel.fiche.note")
        XCTAssertTrue(app.amener(note, essais: 20), "la note, en fin de feuille")
        app.saisir("Culot à vis", dans: note)
        LancementCaptures.capturer("cs-materiel-6-type-inconnu")
        // L'effet ne se lit que sur la carte : la note de la fiche, que la feuille ne porte pas.
        app.toucher(
            app.elementAcces("materiel.fiche.enregistrer"),
            jusqua: app.elementDisant("materiel.objet.5.note", "Culot à vis"))
        XCTAssertTrue(nom.disparait(), "la feuille se ferme : le serveur a pris la correction")
    }

    /// Le périmètre du rangement, à côté du lieu exact (#934, coprofirst#4435) : la carte dit
    /// le lieu servi devant le lieu exact, et la feuille l'offre au choix.
    @MainActor
    func testLePerimetreDuRangementSeLitEtSeChoisit() throws {
        let app = ouvrirLeMateriel()
        XCTAssertTrue(app.libelleAcces("📍 Bât. A").apparait(), "le lieu servi, devant le lieu exact")
        LancementCaptures.capturer("cs-materiel-7-rangement-lieu")

        // Corriger C-01 : son périmètre est déjà retenu ; un bâtiment de plus se choisit d'un toucher.
        let corriger = app.elementAcces("materiel.objet.1.corriger")
        app.deplier(app.elementAcces("materiel.objet.1"))
        XCTAssertTrue(app.amener(corriger, essais: 20), "la fiche, sous la place")
        let nom = app.elementAcces("materiel.fiche.nom")
        app.toucher(corriger, jusqua: nom)
        let autreBatiment = app.elementAcces("materiel.fiche.perimetre.bat_b")
        XCTAssertTrue(app.amener(autreBatiment, essais: 20), "le périmètre, au-dessus du lieu exact")
        XCTAssertTrue(app.elementRetenu("materiel.fiche.perimetre.bat_a").exists, "celui de la fiche est retenu")
        app.retenir(autreBatiment)
        LancementCaptures.capturer("cs-materiel-8-perimetre-du-rangement")
        // Le faux serveur nomme toute autre sélection « Bâtiment A › Toit » : la carte dit ce qu'il REND.
        app.toucher(
            app.elementAcces("materiel.fiche.enregistrer"), jusqua: app.libelleAcces("📍 Bâtiment A › Toit"))
        XCTAssertTrue(nom.disparait(), "la feuille se ferme : le serveur a pris le périmètre")
    }
}
