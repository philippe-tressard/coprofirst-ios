// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Contrat 3.41.0 (#756, #758, coprofirst#3955 à #3962) : la date d'entrée que personne ne connaît ne s'affiche,
// ne se préremplit ni ne se renvoie JAMAIS ; les badges se lisent et se déplacent sous leur bail ; un badge remis
// nomme son locataire. Sous la porte, tout reste comme avant.

private func residence(_ contrat: VersionContrat = .badgesDesBaux) -> Installation {
    Installation(
        adresse: URL(string: "https://badges-bail.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func objet(_ corps: Data?) throws -> [String: Any] {
    let donnees = try #require(corps)
    return try #require(try JSONSerialization.jsonObject(with: donnees) as? [String: Any])
}

private func patch(_ bail: Int) -> String { "PATCH /bailleur/arrivants/\(bail)" }

/// Les baux 5 (entrée connue) et 6 (inconnue) d'une même personne, sur les lots 450 et 15.
private func deuxBaux() throws -> [Bail] { try FixturesArrivants.sansBailleurLus() }

private func acces(
    _ numero: Int, _ type: String = "telecommande", chez: Bool = false, bail: Int? = nil, lot: Int = 450
) -> AccesDuBail {
    AccesDuBail(
        numero: numero, type: type, code: "X-\(numero)", statut: "actif", lotId: lot, chezLocataire: chez,
        bailId: bail, transferable: true, recommande: false)
}

@Suite struct EntreeInconnueTests {
    /// 🔴 Le serveur sert le jour de la SAISIE : ni affiché, ni prérempli, ni renvoyé.
    @Test func leJourDeLaSaisieNeDevientJamaisUneDateDEntree() throws {
        let inconnu = try deuxBaux()[1]
        #expect(!inconnu.entreeConnue)
        #expect(EntreeDuBail.lue(inconnu.dateEntree, connue: false) == TextesAcces.nonRenseignee)
        var correction = CorrectionBail(inconnu)
        #expect(!correction.entreeConnue)
        #expect(FormatsDuSite.jourISO(correction.entree) != inconnu.dateEntree)
        #expect(correction.envoyee.entree == .inchangee)
        correction.nom = "AUTRE"
        #expect(correction.envoyee.entree == .inchangee, "corriger le nom ne touche pas la date")
    }

    @Test func laDateNePartQueTouchee() async throws {
        let bail = try deuxBaux()[0]
        let serveur = ServeurParMethode([patch(5): (.ok, try FixturesArrivants.sansBailleur.dropFirstLastObject())])
        let service = ServiceAPI(transport: { _ in serveur })
        var correction = CorrectionBail(bail)
        #expect(FormatsDuSite.jourISO(correction.entree) == bail.dateEntree)
        try await service.corriger(bail: 5, correction.envoyee, dans: residence())
        #expect(try !objet(serveur.corps(de: patch(5))).keys.contains("date_entree"))

        correction.entree = try #require(FormatsDuSite.lire("2026-11-15"))
        try await service.corriger(bail: 5, correction.envoyee, dans: residence())
        #expect(try objet(serveur.corps(de: patch(5)))["date_entree"] as? String == "2026-11-15")

        correction.entreeConnue = false
        try await service.corriger(bail: 5, correction.envoyee, dans: residence())
        #expect(try objet(serveur.corps(de: patch(5)))["date_entree"] is NSNull, "effacée : un null explicite")
    }

    /// La date saisie gagne les autres baux de la personne qui n'en ont pas ; une date connue ne bouge pas.
    @Test func laDateSaisieComble() async throws {
        let un = try FixturesArrivants.sansBailleur.dropFirstLastObject()
        let serveur = ServeurParMethode([patch(5): (.ok, un), patch(6): (.ok, un)])
        let service = ServiceAPI(transport: { _ in serveur })
        var baux = try deuxBaux()
        baux[0].entreeConnue = false
        var correction = CorrectionBail(baux[0])
        correction.entreeConnue = true
        correction.entree = try #require(FormatsDuSite.lire("2026-11-15"))
        try await service.corriger(baux[0], correction, parmi: baux, dans: residence())
        #expect(try objet(serveur.corps(de: patch(6))).mapValues { "\($0)" } == ["date_entree": "2026-11-15"])

        baux[1].entreeConnue = true
        try await service.corriger(baux[0], correction, parmi: baux, dans: residence())
        #expect(serveur.routes == [patch(5), patch(6), patch(5)])
    }

    /// La création exige une date : inconnue, elle s'efface aussitôt ; connue, rien ne suit.
    @Test func creerSansDateLEffaceEnsuite() async throws {
        let creer = "POST /bailleur/arrivants"
        let un = try FixturesArrivants.sansBailleur.dropFirstLastObject()
        let serveur = ServeurParMethode([creer: (.created, "[\(un)]"), patch(5): (.ok, un)])
        let service = ServiceAPI(transport: { _ in serveur })
        var saisie = SaisieArrivant(entreeConnue: false)
        saisie.lotIds = [450]
        saisie.nom = "EXEMPLE"
        #expect(try await service.accueillirAuLot(saisie, dans: residence()).ton == .success)
        #expect(serveur.routes == [creer, patch(5)])
        #expect(try objet(serveur.corps(de: patch(5)))["date_entree"] is NSNull)

        saisie.entreeConnue = true
        _ = try await service.accueillirAuLot(saisie, dans: residence())
        #expect(serveur.routes == [creer, patch(5), creer])
    }

    /// Le bail est créé : un échec de l'effacement se dit, et ne fait pas recommencer la création.
    @Test func unEffacementManqueSeDitSansRecreer() async throws {
        let un = try FixturesArrivants.sansBailleur.dropFirstLastObject()
        let serveur = ServeurParMethode(["POST /bailleur/arrivants": (.created, "[\(un)]")])
        var saisie = SaisieArrivant(entreeConnue: false)
        saisie.lotIds = [450]
        saisie.nom = "EXEMPLE"
        let avis = try await ServiceAPI(transport: { _ in serveur }).accueillirAuLot(saisie, dans: residence())
        #expect(avis == PhraseAvis(texte: TextesArrivants.creeAuJour, ton: .warning))
    }

    @Test func lesFichesLaDisentAussi() throws {
        let bail = try #require(try FixturesFichesPersonne.fiche(12)?.baux.first)
        #expect(TextesFiches.periode(bail).hasPrefix(TextesAcces.nonRenseignee))
        var connu = bail
        connu.entreeConnue = true
        #expect(TextesFiches.periode(connu) == TextesFiches.duAu(bail.entree, bail.sortie))
    }

    @Test func leBailDuLocataireLaLitDuCorps() {
        #expect(!EntreeDuBail.connue(corps: Data(#"{"date_entree_connue": false}"#.utf8)))
        #expect(EntreeDuBail.connue(corps: Data("{}".utf8)), "absente : connue, comme avant")
    }
}

@Suite struct BadgesSousLesBauxTests {
    /// Un badge du lot chez le locataire sans bail se rend depuis 3.41.0, pas avant ; celui d'un autre, jamais.
    @Test func ceQuiSeRendEtSeRemet() throws {
        let bail = try deuxBaux()[0]
        let ici = BailDesBadges(bail, dans: residence())
        let avant = BailDesBadges(bail, dans: residence(.bienvenue))
        let sien = acces(1, chez: true, bail: 5)
        let sansBail = acces(2, chez: true)
        #expect(ici.rend(sien) && avant.rend(sien) && !ici.remet(sien))
        #expect(ici.rend(sansBail) && !avant.rend(sansBail) && ici.remet(sansBail))
        #expect(!ici.rend(acces(3, chez: true, bail: 9)) && !ici.rend(acces(4, chez: true, lot: 15)))
        #expect(!ici.rend(acces(5)) && ici.remet(acces(5)))
        #expect(ChoixDesAcces(bail: ici, lectureSeule: false, liste: [sansBail]).toutRecuperable)
    }

    @Test func chacunLitLesBadgesParSaRoute() async throws {
        let servi = #"[{"bail_id": 5, "acces": \#(FixturesAccesDuBail.place450)}, {"bail_id": 6, "acces": []}]"#
        let serveur = ServeurParMethode([
            "GET /bailleur/acces-des-baux-du-conseil": (.ok, servi), "GET /bailleur/acces-des-baux": (.ok, servi),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let lus = try await service.badgesDesBaux(vusPar: .conseil, dans: residence())
        #expect(lus[5]?.first?.lotId == 450 && lus[6] == [])
        #expect(try await service.badgesDesBaux(vusPar: .bailleur, dans: residence()) == lus)
        #expect(Set(serveur.routes).count == 2)
    }

    /// Un badge qui a bougé depuis la lecture ne revient pas : le geste le dit, sans annoncer une réussite.
    @Test func rendreUnBadgeDejaRevenuSeDit() async {
        let serveur = ServeurParMethode(["POST /bailleur/arrivants/5/rendre-acces": (.ok, "[]")])
        do {
            try await ServiceAPI(transport: { _ in serveur })
                .deplacer(acces(1, chez: true, bail: 5), .rendre, bail: 5, dans: residence())
            Issue.record("rien n'est revenu")
        } catch {
            #expect(ErreurService.depuis(error).phrase == TextesAcces.aucunARecuperer)
        }
    }

    @MainActor
    @Test func unEchecNeSeRendJamaisCommeAucunBadge() async {
        let badges = BadgesDesBaux()
        let serveur = ServeurParMethode([:])
        let service = ServiceAPI(transport: { _ in serveur })
        await badges.relire(service, vusPar: .conseil, dans: residence(.bienvenue))
        #expect(badges.etat == .nonLus && serveur.routes.isEmpty, "sous la porte, rien ne part")
        await badges.relire(service, vusPar: .conseil, dans: residence())
        #expect(badges.etat == .illisibles)
    }

    @MainActor
    @Test func unBailAbsentDeLaLectureNEstPasSansBadge() {
        let lus = BadgesDesBaux.Etat.lus([5: []])
        #expect(lus.acces(5) == [], "lu, et vide : « aucun badge »")
        #expect(lus.acces(6) == nil, "enregistré depuis : rien ne s'affiche")
        #expect(BadgesDesBaux.Etat.illisibles.acces(5) == nil)
    }

    @Test func laSimulationRendLeBadgeSansBailAuDessusSeulement() throws {
        let tout = BadgesDesignes([])
        #expect(try BadgesSimules().rendre(tout, bail: 5).isEmpty)
        #expect(try BadgesSimules().rendre(tout, bail: 5, sansBailCompris: true).map(\.code) == ["TC-4503"])
    }

    @Test func rienNeRevientSeDitAutrement() {
        #expect(TextesAcces.recuperes(0) == PhraseAvis(texte: TextesAcces.aucunARecuperer, ton: .warning))
        #expect(TextesAcces.recuperes(2) == PhraseAvis(texte: TextesAcces.accesRecuperes))
    }

    /// « Tout récupérer » de Mes badges : le badge du lot remis sans bail compte, comme au serveur.
    @Test func laVueParLocataireSuitLaMemeRegle() throws {
        let bail = try deuxBaux()[0]
        let sansBail = AccesDetenu(
            id: 1, code: "X", statut: "actif", type: "vigik", chezLocataire: true, lotId: bail.lotId)
        #expect(GroupeAcces.grouper([bail], objets: [sansBail], dans: residence())[0].objets == [sansBail])
        #expect(GroupeAcces.grouper([bail], objets: [sansBail], dans: residence(.bienvenue))[0].objets.isEmpty)
    }
}

@Suite struct ChezLeLocataireTests {
    @Test func leParcNommeLeLocataire() async throws {
        let simule = ServiceSimule(delai: .zero)
        let nomme = try #require(try await simule.parc(residence()).first { $0.code == "417D5927" })
        #expect(nomme.chezQui == TextesAcces.chezLeLocataire + Separateur.tiret + "Dominique FICTIF")
        let avant = try #require(try await simule.parc(residence(.bienvenue)).first { $0.code == "417D5927" })
        #expect(avant.chezQui == TextesAcces.chezLeLocataire, "non servi : sans nom")
    }

    @Test func laFicheDuLotAussi() throws {
        let badge = try #require(try FixturesFichesLot.fiche(31)?.acces.first)
        #expect(badge.acces.chezQui?.hasSuffix("Dominique FICTIF") == true)
        #expect(FichesServiesAuDessus(corps: nil).completer([badge]).first?.acces.locataireNom == nil)
    }
}
