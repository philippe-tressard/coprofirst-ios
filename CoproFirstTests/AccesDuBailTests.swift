// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Les baux par personne et les badges d'un bail (#754, coprofirst#3934, #3936, contrat 3.36.0) : la clé
// et le geste se LISENT du corps servi, absents ils ferment ; une correction suit la personne ; les
// badges partent aux noms du contrat, et une sélection vide ne reprend jamais tout.

private func residence(_ contrat: VersionContrat = .accesDuBail) -> Installation {
    Installation(
        adresse: URL(string: "https://badges.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func objet(_ corps: Data?) throws -> [String: Any] {
    let donnees = try #require(corps)
    return try #require(try JSONSerialization.jsonObject(with: donnees) as? [String: Any])
}

private func badge(
    _ numero: Int, _ type: String = "telecommande", chez: Int? = nil, transferable: Bool = true,
    recommande: Bool = false
) -> AccesDuBail {
    AccesDuBail(
        numero: numero, type: type, code: "X-\(numero)", statut: "actif", chezLocataire: chez != nil, bailId: chez,
        transferable: transferable, recommande: recommande)
}

/// Le bail 5 de l'API simulée, sur le lot 450.
private let bailCinq = Bail(
    id: 5, lotId: 450, statut: "actif", dateEntree: "2026-12-01", objets: [])

@Suite struct BauxParPersonneTests {
    /// Les trois lectures passent par le corps servi : la clé et le geste y sont relus.
    @Test func laCleEtLeGesteSeLisentDuCorpsServi() async throws {
        let serveur = ServeurParMethode([
            "GET /bailleur/baux-du-conseil": (.ok, FixturesArrivants.sansBailleur),
            "GET /bailleur/mes-baux": (.ok, FixturesAcces.baux),
            "GET /bailleur/tous-les-baux": (.ok, FixturesAcces.baux),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let conseil = try await service.bauxDuConseil(residence())
        #expect(conseil.map(\.accesParLeConseil) == [true, false])
        #expect(GroupesDeBaux.parLocataire(conseil).map(\.baux.count) == [2], "une personne, un bloc")
        for tous in [true, false] {
            let baux = try await service.baux(residence(), tous: tous)
            #expect(baux.map(\.cleServie) == ["compte:81", "nom:locataire du lot 32", "compte:80"])
            #expect(baux.allSatisfy { !$0.accesParLeConseil }, "absent : non")
        }
    }

    @Test func unCorpsAbsentOuIllisibleFerme() {
        for corps in [nil, Data("non".utf8), Data(#"[{"id": 5}]"#.utf8)] {
            let lu = BauxServisAuDessus(corps: corps)
            #expect(lu.cle(5) == nil)
            #expect(!lu.accesParLeConseil(5))
        }
    }

    /// Corriger le nom sur un bail suit la personne, sans toucher la sortie prévue des autres.
    @Test func uneCorrectionSuitLaPersonne() async throws {
        let un = try FixturesArrivants.sansBailleur.dropFirstLastObject()
        let serveur = ServeurParMethode([
            "PATCH /bailleur/arrivants/5": (.ok, un), "PATCH /bailleur/arrivants/6": (.ok, un),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let baux = try FixturesArrivants.sansBailleurLus()
        var correction = CorrectionBail(baux[0])
        correction.nom = "AUTRE"
        try await service.corriger(baux[0], correction, parmi: baux, dans: residence())
        #expect(serveur.routes == ["PATCH /bailleur/arrivants/5", "PATCH /bailleur/arrivants/6"])
        let reporte = try objet(serveur.corps(de: "PATCH /bailleur/arrivants/6"))
        #expect(reporte["locataire_nom"] as? String == "AUTRE")
        #expect(reporte.keys.contains("date_sortie_prevue") == false, "propre à chaque bail")
    }

    /// Ni une sortie prévue seule, ni un homonyme à la saisie différente, ni un bail terminé ne suivent.
    @Test func ceQuiNeSuitPas() async throws {
        let serveur = ServeurParMethode([
            "PATCH /bailleur/arrivants/5": (.ok, try FixturesArrivants.sansBailleur.dropFirstLastObject())
        ])
        var baux = try FixturesArrivants.sansBailleurLus()
        var sortie = CorrectionBail(baux[0])
        sortie.avecSortiePrevue = true
        try await ServiceAPI(transport: { _ in serveur }).corriger(baux[0], sortie, parmi: baux, dans: residence())
        #expect(serveur.routes == ["PATCH /bailleur/arrivants/5"])

        #expect(baux.autresDeLaPersonne(que: baux[0]).map(\.id) == [6])
        baux[1].locataireEmail = " ARRIVANT.450@example.com "
        #expect(baux.autresDeLaPersonne(que: baux[0]).map(\.id) == [6], "casse et blancs ne comptent pas")
        baux[1].locataireTelephone = "01 99 00 00 46"
        #expect(baux.autresDeLaPersonne(que: baux[0]).isEmpty, "un homonyme n'est pas la même personne")
        baux[1].locataireTelephone = baux[0].locataireTelephone
        baux[1].statut = "termine"
        #expect(baux.autresDeLaPersonne(que: baux[0]).isEmpty)
    }

    @Test func laSimulationGardeLeBlocApresUneCorrection() throws {
        let magasin = BauxSimules()
        let depart = try magasin.conseil().filter { [5, 6].contains($0.id) }
        var correction = CorrectionBail(depart[0])
        correction.nom = "AUTRE"
        let coordonnees = try #require(correction.envoyee.coordonnees)
        for bail in [5, 6] { try magasin.corriger(bail: bail, .init(report: coordonnees)) }
        let apres = try magasin.conseil().filter { [5, 6].contains($0.id) }
        #expect(GroupesDeBaux.parLocataire(apres).count == 1)
        #expect(apres[1].dateSortiePrevue == "2027-11-30", "la sortie prévue du second reste")
    }
}

@Suite struct ChoixDesAccesTests {
    private let cinq = BailDesBadges(bailCinq, dans: residence())

    @Test func laPorteSeFermeSousLeContrat() async {
        #expect(residence().sert(.accesDuBail))
        #expect(!residence(.arrivants).sert(.accesDuBail))
        await #expect(throws: ErreurService.self) {
            try await ServiceSimule(delai: .zero).acces(bail: 5, vuPar: .conseil, dans: residence(.arrivants))
        }
    }

    @Test func lesRecommandesSontRetenusDOffice() {
        var choix = ChoixDesAcces(
            bail: cinq, lectureSeule: false,
            liste: [badge(1, recommande: true), badge(2), badge(3, transferable: false), badge(4, chez: 9)])
        #expect(choix.aTransferer.map(\.numero) == [1])
        choix.basculer(badge(2))
        choix.basculer(badge(3, transferable: false))
        choix.basculer(badge(4, chez: 9))
        #expect(choix.aTransferer.map(\.numero) == [1, 2], "ni l'inactif, ni celui d'un autre bail")
        choix.toutLacher()
        #expect(choix.retenus.isEmpty)
        choix.retenirLesRecommandes()
        #expect(choix.aTransferer.map(\.numero) == [1])
    }

    /// Relu après un geste, rien n'est retenu : le badge repris ne repart pas au toucher suivant.
    @Test func apresUnGesteRienNEstRetenu() {
        let choix = ChoixDesAcces(
            bail: cinq, lectureSeule: false, liste: [badge(1, recommande: true)], preselection: false)
        #expect(choix.retenus.isEmpty && choix.recommandes)
    }

    /// Sous 3.41.0, le serveur ne reprend que les badges de CE bail : ni celui d'un autre, ni celui sans bail.
    @Test func toutRecupererNeVautQuePourCeBail() {
        var sansBail = badge(1)
        sansBail.chezLocataire = true
        #expect(!ChoixDesAcces(bail: cinq, lectureSeule: false, liste: [sansBail, badge(2, chez: 9)]).toutRecuperable)
        #expect(ChoixDesAcces(bail: cinq, lectureSeule: false, liste: [sansBail, badge(3, chez: 5)]).toutRecuperable)
    }

    /// Un badge et une télécommande de même numéro sont deux accès.
    @Test func leTypeDepartageDeuxNumerosEgaux() {
        var choix = ChoixDesAcces(bail: cinq, lectureSeule: false, liste: [badge(1, "vigik"), badge(1, chez: 5)])
        choix.basculer(badge(1, "vigik"))
        #expect(BadgesDesignes(choix.aTransferer) == BadgesDesignes([badge(1, "vigik")]))
        #expect(choix.aRecuperer.isEmpty)
        choix.basculer(badge(1, chez: 5))
        #expect(choix.aRecuperer.map(\.type) == ["telecommande"])
    }

    @Test func enLectureSeuleRienNeSeRetient() {
        var choix = ChoixDesAcces(
            bail: cinq, lectureSeule: true, liste: [badge(1, recommande: true), badge(2, chez: 5)])
        choix.basculer(badge(1, recommande: true))
        #expect(choix.retenus.isEmpty && !choix.toutRecuperable && !choix.recommandes)
    }
}

/// Le bailleur et le conseil, chacun par ses routes (#754, #770) : même corps, mêmes gardes, mêmes réponses.
@Suite struct AccesDuBailRequetesTests {
    private struct Routes { let lire: String, remettre: String, rendre: String }

    private static func routes(_ lecteur: LecteurDuBail) -> Routes {
        switch lecteur {
        case .conseil:
            Routes(
                lire: "GET /bailleur/arrivants/5/acces", remettre: "POST /bailleur/arrivants/5/remettre-acces",
                rendre: "POST /bailleur/arrivants/5/rendre-acces")
        case .bailleur:
            Routes(
                lire: "GET /bailleur/baux/5/acces", remettre: "POST /bailleur/baux/5/transferer-acces",
                rendre: "POST /bailleur/baux/5/recuperer-acces")
        }
    }

    @Test(arguments: LecteurDuBail.allCases)
    func lesBadgesPartentAuxNomsDuContrat(_ lecteur: LecteurDuBail) async throws {
        let routes = Self.routes(lecteur)
        let servi = FixturesAccesDuBail.place450
        let serveur = ServeurParMethode([
            routes.lire: (.ok, servi), routes.remettre: (.ok, servi), routes.rendre: (.ok, servi),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let lus = try await service.acces(bail: 5, vuPar: lecteur, dans: residence())
        #expect(lus.map(\.recommande) == [true, false, false])
        let badges = BadgesDesignes([badge(7, "vigik"), badge(4)])
        #expect(try await service.remettre(badges, bail: 5, par: lecteur, dans: residence()) == lus, "ceux partis")
        #expect(try await service.rendre(badges, bail: 5, par: lecteur, dans: residence()) == lus, "ceux revenus")
        #expect(serveur.routes == [routes.lire, routes.remettre, routes.rendre])
        for route in [routes.remettre, routes.rendre] {
            let lu = try objet(serveur.corps(de: route))
            #expect(lu["vigik_ids"] as? [Int] == [7] && lu["tc_ids"] as? [Int] == [4])
        }
    }

    /// 🔴 Une liste vide reprend TOUT : un choix vide ne part pas, seul « Tout récupérer » l'envoie.
    @Test(arguments: LecteurDuBail.allCases)
    func unChoixVideNePartJamais(_ lecteur: LecteurDuBail) async throws {
        let rendre = Self.routes(lecteur).rendre
        let serveur = ServeurParMethode([rendre: (.ok, "[]")])
        let service = ServiceAPI(transport: { _ in serveur })
        _ = try await service.rendre(BadgesDesignes([]), bail: 5, par: lecteur, dans: residence())
        _ = try await service.remettre(BadgesDesignes([]), bail: 5, par: lecteur, dans: residence())
        #expect(serveur.routes.isEmpty)
        _ = try await service.rendre(nil, bail: 5, par: lecteur, dans: residence())
        #expect(serveur.routes == [rendre])
    }

    @Test func chacunLitLHistoriqueParSaRoute() async throws {
        let servi = FixturesAccesDuBail.historique
        let serveur = ServeurParMethode([
            "GET /bailleur/arrivants/6/acces/historique": (.ok, servi),
            "GET /bailleur/baux/6/acces/historique": (.ok, servi),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let lignes = try await service.historique(bail: 6, vuPar: .conseil, dans: residence())
        #expect(try await service.historique(bail: 6, vuPar: .bailleur, dans: residence()) == lignes)
        #expect(serveur.routes.count == 2 && Set(serveur.routes).count == 2)
        #expect(
            lignes.map(TextesAccesDuBail.geste) == ["remis au locataire par Camille EXEMPLE", "rendu à la fin du bail"])
    }

    @Test(arguments: LecteurDuBail.allCases)
    func leRefusDuServeurSeDit(_ lecteur: LecteurDuBail) async {
        let routes = Self.routes(lecteur)
        let refus = (HTTPResponse.Status.badRequest, #"{"detail": "Accès inactif"}"#)
        let serveur = ServeurParMethode([routes.remettre: refus, routes.rendre: refus])
        let service = ServiceAPI(transport: { _ in serveur })
        let choix = BadgesDesignes([badge(4)])
        for remettre in [true, false] {
            do {
                _ =
                    try await remettre
                    ? service.remettre(choix, bail: 5, par: lecteur, dans: residence())
                    : service.rendre(choix, bail: 5, par: lecteur, dans: residence())
                Issue.record("le refus doit remonter")
            } catch {
                #expect(ErreurService.depuis(error).phrase == "Accès inactif")
            }
        }
    }
}

@Suite struct BadgesSimulesTests {
    private let cinq = BailDesBadges(bailCinq, dans: residence())

    @Test func confierPuisToutReprendre() throws {
        let magasin = BadgesSimules()
        let depart = ChoixDesAcces(bail: cinq, lectureSeule: false, liste: try magasin.acces(bail: 5))
        #expect(depart.aTransferer.map(\.code) == ["TC-4501"])
        _ = try magasin.remettre(BadgesDesignes(depart.aTransferer), bail: 5)
        let confie = ChoixDesAcces(bail: cinq, lectureSeule: false, liste: try magasin.acces(bail: 5))
        #expect(confie.toutRecuperable && confie.aTransferer.isEmpty)
        _ = try magasin.rendre(BadgesDesignes([]), bail: 5)
        // Celui du lot chez le locataire sans bail (TC-4503) ne revient qu'au contrat 3.41.0 (#756).
        #expect(try !magasin.acces(bail: 5).contains { $0.bailId == 5 })
        #expect(try magasin.acces(bail: 5).filter(\.chezLocataire).map(\.code) == ["TC-4503"])
        #expect(try magasin.historique(bail: 5).map(\.geste) == ["rendu", "remis"])
    }
}
