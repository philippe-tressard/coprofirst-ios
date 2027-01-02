// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le Paramétrage, en partie (#16), contre l'API simulée : l'administrateur y ouvre ses
/// quatre onglets et « Sur le site » ; l'opérateur, la seule Maintenance. Recherche par
/// identifiant, jamais par type ; un onglet hors de l'écran se fait défiler avant d'être
/// touché. Captures : `LancementCaptures`.
final class AdminUITests: XCTestCase {
    @MainActor
    func testLeParametrageDeLAdministrateur() throws {
        let app = ouvrirLeParametrage(["-compte", "administrateur"])
        let aTraiter = app.elementAcces("onglet.a_traiter")
        XCTAssertTrue(aTraiter.apparait(), "la barre d'onglets")
        for id in ["utilisateurs", "telemetry"] {
            XCTAssertTrue(app.elementAcces("onglet.\(id)").exists, "l'onglet \(id)")
        }
        // Les rubriques du site, sur ce que l'app porte (#905) : Personnes, Exploitation, puis « Sur le site ».
        for ids in ["a_traiter.utilisateurs.telemetry", "maintenance", "sur-le-site"] {
            XCTAssertTrue(app.elementAcces("rubrique.\(ids)").exists, "la rubrique \(ids)")
        }
        XCTAssertFalse(app.rubrique(de: "imports").exists, "un onglet du site seul n'est pas dans la barre")

        // À traiter : la file du conseil, puis une demande de profil approuvée.
        let demande = app.elementAcces("admin.demande.41")
        Attente.repeter(auPlus: 8, tantQue: !demande.sonde() || !demande.isHittable) { app.swipeUp() }
        XCTAssertTrue(demande.exists, "les demandes de profil")
        LancementCaptures.capturer("admin-1-a-traiter")
        app.toucher(app.elementAcces("admin.demande.41.approuver"))
        XCTAssertTrue(demande.disparait(), "la demande quitte la file")

        lesUtilisateurs(app)
        laTelemetrie(app)
        laMaintenance(app, operateur: false)
        surLeSite(app, attendus: ["imports", "copropriete", "smtp"])
    }

    /// #793 : sous « Audit lots », laissé au site, le chemin vers les baux, comme sur le site ;
    /// l'administrateur du conseil arrive sur l'onglet de l'Espace CS.
    @MainActor
    func testDAuditLotsOnVaAuxBauxDeLEspaceCS() throws {
        let app = ouvrirLeParametrage(["-compte", "administrateur"])
        let chemin = app.elementAcces("site.chemin.audit_lots")
        app.toucher(app.elementAcces("rubrique.sur-le-site"), jusqua: chemin)
        app.toucher(chemin, jusqua: app.elementRetenu("onglet.baux"))
    }

    /// L'administrateur seul n'a pas l'Espace CS au menu : le chemin lui est offert quand même. Qu'il
    /// ouvre la page du site se prouve sans réseau (`unePageHorsDuMenuSOuvreSurLeSite`).
    @MainActor
    func testLAdministrateurSeulAUnCheminVersLesBaux() throws {
        let app = ouvrirLeParametrage(["-compte", "administrateur-seul"])
        app.toucher(app.elementAcces("rubrique.sur-le-site"), jusqua: app.elementAcces("site.chemin.audit_lots"))
    }

    /// #94 : sur une instance commune, la fiche du compte opérateur dit « Opérateur désigné
    /// par l'exploitant » ; sur son propre compte, la confirmation dit « votre compte ».
    @MainActor
    func testLaFicheDitLExploitantEtVotreCompte() throws {
        let app = ouvrirLeParametrage(["-compte", "administrateur", "-instance-commune"])
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateurs.recherche"))
        let parExploitant = app.elementAcces("admin.fiche.operateur-exploitant")
        ouvrirLaFiche("sacha", 15, app)
        Attente.repeter(auPlus: 6, tantQue: !parExploitant.sonde()) { app.swipeUp() }
        XCTAssertTrue(parExploitant.exists, "le texte, à la place du geste")
        XCTAssertFalse(app.elementAcces("admin.fiche.role.operateur").exists, "aucun geste non servi")
        LancementCaptures.capturer("admin-3-fiche-operateur-exploitant")
        app.toucherJusquaDisparition(app.elementAcces("admin.fiche.fermer"))

        ouvrirLaFiche("camille", 11, app)
        let retirerCS = app.elementAcces("admin.fiche.role.conseil_syndical")
        Attente.repeter(auPlus: 6, tantQue: !retirerCS.sonde()) { app.swipeUp() }
        app.toucher(retirerCS)
        XCTAssertTrue(
            app.libelleAcces("Retirer le rôle Conseil syndical de votre compte").apparait(),
            "la confirmation dit « votre compte »")
        LancementCaptures.capturer("admin-3-fiche-votre-compte")
    }

    /// #895 : la touche Rechercher ferme le clavier, la saisie reste — ce qui rend la barre du bas, et au
    /// pliable ouvert les intercalaires (`CarnetDuPliableUITests`, que la CI ne joue pas).
    @MainActor
    func testRechercherFermeLeClavierEtGardeLaSaisie() throws {
        let app = LancementCaptures.lancer(arguments: ["-compte", "administrateur"])
        app.ouvrirDansPlus("Admin", jusqua: app.elementAcces("rubrique.maintenance"))
        let champ = app.elementAcces("admin.utilisateurs.recherche")
        app.toucherLOnglet(app.elementAcces("onglet.utilisateurs"), jusqua: champ)
        app.saisir("ex", dans: champ)
        XCTAssertTrue(app.keyboards.firstMatch.apparait(), "le clavier")
        app.fermerParRechercher(champ)
        XCTAssertEqual(champ.value as? String, "ex", "la saisie reste")
    }

    /// #859 : « + Admin » demande le mot de passe, un refus reste dans la feuille ; le nom
    /// changé se confirme depuis la fiche.
    @MainActor
    func testLeRoleSousMotDePasseEtLeNomAConfirmer() throws {
        let app = ouvrirLeParametrage(["-compte", "administrateur"])
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateurs.recherche"))
        ouvrirLaFiche("alix", 13, app)
        let ajouter = app.elementAcces("admin.fiche.role.admin")
        Attente.repeter(auPlus: 6, tantQue: !ajouter.sonde()) { app.swipeUp() }
        let motDePasse = app.elementAcces("admin.role.motDePasse")
        app.toucher(ajouter, jusqua: motDePasse)
        LancementCaptures.capturer("admin-3-role-mot-de-passe")
        app.saisir("refuse", dans: motDePasse)
        app.toucher(app.elementAcces("admin.role.confirmer"))
        XCTAssertTrue(app.libelleAcces("Mot de passe actuel incorrect.").apparait(), "la phrase du serveur")
        app.saisir("-bis", dans: motDePasse)
        app.toucher(app.elementAcces("admin.role.confirmer"))
        XCTAssertTrue(motDePasse.disparait(), "le rôle donné ferme la feuille")
        XCTAssertTrue(app.elementAcces("admin.fiche.fermer").disparait(), "puis la fiche")

        ouvrirLaFiche("dominique", 12, app)
        let confirmerLeNom = app.elementAcces("admin.fiche.confirmer-nom")
        XCTAssertTrue(confirmerLeNom.apparait(), "un nom à confirmer")
        LancementCaptures.capturer("admin-3-nom-a-confirmer")
        app.toucher(confirmerLeNom)
        XCTAssertTrue(app.elementAcces("admin.fiche.fermer").disparait(), "le geste ferme la fiche")
    }

    /// #868 : sans mot de passe (compte Google), « + Admin » offre le lien qui en fait choisir un.
    @MainActor
    func testSansMotDePasseLeRoleOffreLeLien() throws {
        let app = ouvrirLeParametrage(["-compte", "sans-mot-de-passe"])
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateurs.recherche"))
        ouvrirLaFiche("alix", 13, app)
        let ajouter = app.elementAcces("admin.fiche.role.admin")
        Attente.repeter(auPlus: 6, tantQue: !ajouter.sonde()) { app.swipeUp() }
        let recevoir = app.elementAcces("admin.role.recevoirLeLien")
        app.toucher(ajouter, jusqua: recevoir)
        XCTAssertFalse(app.elementAcces("admin.role.motDePasse").exists, "aucun champ à remplir")
        LancementCaptures.capturer("admin-3-role-sans-mot-de-passe")
        app.toucher(recevoir)
        XCTAssertTrue(app.elementAcces("admin.role.lienParti").apparait(), "le lien est parti")
    }

    @MainActor
    func testLaMaintenanceDeLOperateur() throws {
        let app = ouvrirLeParametrage(["-compte", "operateur"])
        let maintenance = app.elementAcces("onglet.maintenance")
        XCTAssertTrue(maintenance.apparait(), "la barre d'onglets")
        XCTAssertFalse(app.rubrique(de: "a_traiter").exists, "l'opérateur n'a que l'Exploitation")
        XCTAssertFalse(app.rubrique(de: "utilisateurs").exists)
        laMaintenance(app, operateur: true)
        surLeSite(app, attendus: ["installation", "installations"])
    }

    // MARK: - Les onglets

    @MainActor
    private func lesUtilisateurs(_ app: XCUIApplication) {
        app.toucherLOnglet(
            app.elementAcces("onglet.utilisateurs"), jusqua: app.elementAcces("admin.utilisateur.11"))
        let camille = app.elementAcces("admin.utilisateur.11")
        XCTAssertTrue(camille.apparait(), "la liste des comptes")
        LancementCaptures.capturer("admin-2-utilisateurs")
        app.saisir("dominique", dans: app.elementAcces("admin.utilisateurs.recherche"))
        let dominique = app.elementAcces("admin.utilisateur.12")
        XCTAssertTrue(dominique.apparait())
        XCTAssertTrue(camille.disparait(), "la recherche filtre")
        app.toucher(dominique, jusqua: app.elementAcces("admin.fiche.fermer"))
        LancementCaptures.capturer("admin-3-fiche")
        // Les gestes sont au bas du formulaire, dont les cellules naissent au défilement.
        let communaute = app.elementAcces("admin.fiche.communaute")
        let supprimer = app.elementAcces("admin.fiche.supprimer")
        Attente.repeter(auPlus: 6, tantQue: !supprimer.exists) { app.swipeUp() }
        XCTAssertTrue(supprimer.exists, "l'administrateur peut supprimer")
        XCTAssertTrue(communaute.exists, "l'administrateur peut interdire la communauté")
        LancementCaptures.capturer("admin-3-fiche-gestes")
        app.toucher(communaute)
        XCTAssertTrue(communaute.disparait(), "le geste ferme la fiche")
        lesGestesDeRole(app)
    }

    /// Les gestes de rôle que le serveur sert (#89) : Alix, copropriétaire, peut recevoir
    /// le conseil syndical ; le geste confirmé ferme la fiche.
    @MainActor
    private func lesGestesDeRole(_ app: XCUIApplication) {
        ouvrirLaFiche("alix", 13, app)
        let ajouterCS = app.elementAcces("admin.fiche.role.conseil_syndical")
        Attente.repeter(auPlus: 6, tantQue: !ajouterCS.exists) { app.swipeUp() }
        XCTAssertTrue(ajouterCS.exists, "« + CS », servi par le serveur")
        XCTAssertFalse(app.elementAcces("admin.fiche.role.operateur").exists, "aucun geste non servi")
        LancementCaptures.capturer("admin-3-fiche-roles")
        app.toucher(ajouterCS)
        let confirmer = app.buttons["Confirmer"].firstMatch
        XCTAssertTrue(confirmer.apparait(), "la confirmation du geste")
        app.toucher(confirmer)
        XCTAssertTrue(ajouterCS.disparait(), "le geste ferme la fiche")
    }

    @MainActor
    private func laTelemetrie(_ app: XCUIApplication) {
        app.toucherLOnglet(
            app.elementAcces("onglet.telemetry"), jusqua: app.elementAcces("admin.telemetrie.indicateurs"))
        XCTAssertTrue(app.elementAcces("admin.telemetrie.indicateurs").apparait(), "les nombres clés")
        XCTAssertTrue(app.elementAcces("admin.telemetrie.filtre").exists, "le filtre que le serveur propose")
        LancementCaptures.capturer("admin-4-telemetrie-jour")
        app.toucher(
            app.elementAcces("admin.telemetrie.vue.annee"), jusqua: app.elementAcces("admin.telemetrie.graphe"))
        XCTAssertFalse(app.elementAcces("admin.telemetrie.filtre").exists, "rien à écarter sur douze mois")
        XCTAssertTrue(app.elementAcces("admin.telemetrie.cumules").apparait(), "des cumuls, pas des personnes")
        LancementCaptures.capturer("admin-5-telemetrie-annee")
        // L'accès, site ou application, servi au-dessus du plancher (coprofirst#2726), sous le graphe.
        let accesApp = app.elementAcces("admin.telemetrie.acces.ios")
        Attente.repeter(auPlus: 6, tantQue: !accesApp.exists) { app.swipeUp() }
        XCTAssertTrue(accesApp.exists, "les vues de l'app, servies")
    }

    /// L'opérateur lit la santé des tâches, l'administrateur le dernier export : chacun ce
    /// que sa route lui sert.
    @MainActor
    private func laMaintenance(_ app: XCUIApplication, operateur: Bool) {
        let effet = app.elementAcces(operateur ? "admin.tache.backup" : "admin.maintenance.export")
        app.toucherLOnglet(app.elementAcces("onglet.maintenance"), jusqua: effet)
        if operateur {
            XCTAssertTrue(app.elementAcces("admin.tache.backup").apparait(), "la santé des tâches")
            XCTAssertFalse(app.elementAcces("admin.maintenance.export").exists)
            LancementCaptures.capturer("admin-6-maintenance-operateur")
        } else {
            XCTAssertTrue(app.elementAcces("admin.maintenance.export").apparait(), "l'export")
            XCTAssertFalse(app.elementAcces("admin.tache.backup").exists, "la supervision est à l'opérateur")
            LancementCaptures.capturer("admin-6-maintenance-administrateur")
        }
    }

    @MainActor
    private func surLeSite(_ app: XCUIApplication, attendus: [String]) {
        app.toucher(
            app.elementAcces("rubrique.sur-le-site"), jusqua: app.elementAcces("site.onglet.\(attendus[0])"))
        for id in attendus {
            XCTAssertTrue(app.elementAcces("site.onglet.\(id)").apparait(), "le lien vers \(id)")
        }
        LancementCaptures.capturer("admin-7-sur-le-site")
    }

    // MARK: - Aides

    /// La fiche du compte `id`, trouvée par la recherche.
    @MainActor
    private func ouvrirLaFiche(_ recherche: String, _ id: Int, _ app: XCUIApplication) {
        let champ = app.elementAcces("admin.utilisateurs.recherche")
        XCTAssertTrue(champ.apparait(), "la liste des comptes")
        app.saisir(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + recherche, dans: champ)
        let ligne = app.elementAcces("admin.utilisateur.\(id)")
        XCTAssertTrue(ligne.apparait())
        // Jusqu'à la fiche (#534) : nu, un toucher perdu sous charge n'était pas rejoué, et la fiche
        // manquait 30 s plus loin (même classe que #532). Le clavier de la recherche, s'il couvre la
        // ligne, se ferme d'abord (`toucherUneFois`).
        app.toucher(ligne, jusqua: app.elementAcces("admin.fiche.fermer"))
    }

    @MainActor
    private func ouvrirLeParametrage(_ arguments: [String]) -> XCUIApplication {
        let app = LancementCaptures.lancer(arguments: arguments)
        XCTAssertTrue(app.descendants(matching: .any)["Plus"].firstMatch.apparait())
        // La rubrique de la Maintenance : l'administrateur comme l'opérateur l'ont, ouverte ou non (#905).
        let maintenance = app.elementAcces("rubrique.maintenance")
        // Le compte technique n'a que l'administration (`acces_menu`, #355) : sa page tient
        // dans la barre, devant « Plus ».
        let dansLaBarre = app.tabBars.buttons["Admin"]
        if dansLaBarre.exists {
            app.toucher(dansLaBarre, jusqua: maintenance)
            return app
        }
        // « Plus », puis « Admin », chacun jusqu'à son effet : un toucher perdu sous charge se
        // reprend, et se déclare (#183). Nu, le toucher de « Plus » laissait le Fil, et « Admin »
        // restait introuvable (#669, main 4f668eea).
        app.ouvrirDansPlus("Admin", jusqua: maintenance)
        return app
    }
}
