// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// L'historique d'un bail, les baux supprimés et tous les baux du locataire (#767, coprofirst#3974, contrat
// 4.5.0) : chacun lit par SA route, aucune ne part sous la porte, un échec ne se rend jamais comme un vide, et
// le locataire ne fait que lire.

private func residence(_ contrat: VersionContrat = .historiqueDuBail) -> Installation {
    Installation(
        adresse: URL(string: "https://historique.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private typealias Fixtures = FixturesHistoriqueDuBail

@Suite struct HistoriqueDuBailTests {
    private static let routes: [LecteurDesBaux: (gestes: String, supprimes: String)] = [
        .conseil: ("GET /bailleur/arrivants/3/historique", "GET /bailleur/baux-supprimes-du-conseil"),
        .bailleur: ("GET /bailleur/baux/3/historique", "GET /bailleur/baux-supprimes"),
        .locataire: ("GET /bailleur/mes-locations/3/historique", "GET /bailleur/mes-locations-supprimees"),
    ]

    @Test(arguments: LecteurDesBaux.allCases)
    func chacunLitParSesDeuxRoutes(_ lecteur: LecteurDesBaux) async throws {
        let siennes = try #require(Self.routes[lecteur])
        let serveur = ServeurParMethode([
            siennes.gestes: (.ok, Fixtures.gestes), siennes.supprimes: (.ok, Fixtures.supprimes),
        ])
        let service = ServiceAPI(transport: { _ in serveur })
        let historiques = try #require(HistoriquesDesBaux(service, vusPar: lecteur, dans: residence()))
        #expect(try await historiques.gestes(3).count == 5)
        #expect(try await historiques.supprimes().map(\.lot) == ["Bât. B / Logement (lot 31)"])
        #expect(serveur.routes == [siennes.gestes, siennes.supprimes])
    }

    /// Les phrases du serveur s'affichent telles quelles ; sans auteur, la date seule.
    @Test func unGesteSeLitTelQueServi() throws {
        let gestes = try Fixtures.lus(Fixtures.gestes)
        #expect(gestes[0].texte == "Bail corrigé")
        #expect(gestes[0].precisions.count == 2 && gestes[0].precisions[1] == "Notes")
        #expect(gestes[0].precisions[0].hasPrefix("Date d'entrée : 01/08/2025"))
        let date = FormatsDuSite.dateHeure(gestes[0].le)
        #expect(
            TextesHistoriqueDuBail.signature(gestes[0]) == "par Camille EXEMPLE" + Separateur.point + date)
        #expect(gestes[3].auteur == nil && gestes[3].precisions.isEmpty, "`precisions` absent : aucune")
        #expect(TextesHistoriqueDuBail.signature(gestes[3]) == FormatsDuSite.dateHeure(gestes[3].le))
    }

    @Test(arguments: LecteurDesBaux.allCases)
    func sousLaPorteAucunHistorique(_ lecteur: LecteurDesBaux) {
        #expect(HistoriquesDesBaux(ServiceAPI(), vusPar: lecteur, dans: residence(.badgesDesBaux)) == nil)
        #expect(HistoriquesDesBaux(nil, vusPar: lecteur, dans: residence()) == nil, "service absent")
    }

    @Test(arguments: LecteurDesBaux.allCases)
    func unEchecRemonte(_ lecteur: LecteurDesBaux) async throws {
        let service = ServiceAPI(transport: { _ in ServeurParMethode([:]) })
        let historiques = try #require(HistoriquesDesBaux(service, vusPar: lecteur, dans: residence()))
        await #expect(throws: ErreurService.self) { try await historiques.gestes(3) }
        await #expect(throws: ErreurService.self) { try await historiques.supprimes() }
    }
}

@MainActor
@Suite struct LocationsTests {
    private static let locations = "GET /bailleur/mes-locations"
    private static let monBail = "GET /bailleur/mon-bail"

    private func charger(
        _ servis: [String: (HTTPResponse.Status, String)], _ contrat: VersionContrat = .historiqueDuBail,
        dans etat: EtatAcces = EtatAcces()
    ) async -> (EtatAcces, ServeurParMethode) {
        let serveur = ServeurParMethode(servis)
        await etat.charger(
            residence(contrat), avec: ServiceAPI(transport: { _ in serveur }),
            droits: DroitsAcces(ProfilResidence(statut: "locataire", roles: ["résident"])))
        return (etat, serveur)
    }

    /// Un propriétaire, une carte ; sans compte, une carte aussi, qui le dit.
    @Test func lesLotsLouesSeGroupentParProprietaire() async throws {
        let (etat, serveur) = await charger([Self.locations: (.ok, Fixtures.mesLocations)])
        guard case .lues(let lues) = etat.locations else {
            Issue.record("locations non lues : \(etat.locations)")
            return
        }
        let groupes = GroupesDeBaux.par(lues.filter(\.bail.enCours), cle: \.cleProprietaire)
        #expect(groupes.map { $0.baux.map(\.id) } == [[3, 7], [8]])
        #expect(groupes.map(\.baux[0].proprietaire.nom) == ["Sacha EXEMPLE", "Propriétaire sans compte"])
        #expect(lues.filter(\.bail.termine).map(\.id) == [2])
        #expect(!serveur.routes.contains(Self.monBail), "toutes ses locations remplacent le bail unique")
        #expect(serveur.routes.allSatisfy { $0.hasPrefix("GET ") }, "le locataire ne fait que lire")
    }

    @Test func uneLocationPorteSonLotSesBadgesEtSesObjets() throws {
        let lues = try Fixtures.locationsLues()
        #expect(lues[0].lot.intitule == "Bât. A / Logement 21 (lot 15)")
        #expect(lues[0].lot.typeLu == "Appartement – T3" && lues[0].lot.etageLu == "2ème")
        #expect(lues[0].badges.map(\.code) == ["A4F21C09"])
        #expect(lues[0].bail.objets.map(\.libelle) == ["Clé de la porte palière"])
        #expect(!lues[1].bail.entreeConnue, "une date que personne ne connaît se dit telle")
        #expect(lues[2].proprietaire.courriel == nil && lues[2].proprietaire.telephone == nil)
    }

    /// Une lecture en échec se dit ; déjà lues, les locations restent ; une liste servie vide est un vide, elle.
    @Test func unEchecNeSeRendPasCommeAucunBail() async throws {
        let (etat, _) = await charger([:])
        guard case .illisibles(let phrase) = etat.locations else {
            Issue.record("l'échec doit se dire : \(etat.locations)")
            return
        }
        #expect(!phrase.isEmpty)
        _ = await charger([Self.locations: (.ok, "[]")], dans: etat)
        #expect(etat.locations == .lues([]))
        _ = await charger([Self.locations: (.ok, Fixtures.mesLocations)], dans: etat)
        let avant = etat.locations
        _ = await charger([:], dans: etat)
        #expect(etat.locations == avant, "un échec garde ce qui était lu")
    }

    @Test func sousLaPorteLeBailUniqueReste() async throws {
        let (etat, serveur) = await charger([:], .badgesDesBaux)
        #expect(etat.locations == .nonServies)
        #expect(serveur.routes.contains(Self.monBail) && !serveur.routes.contains(Self.locations))
    }
}

/// Une lecture refusée ne se rend ni « Vacant » au bailleur, ni « Aucun bail actif » au locataire (#818).
@MainActor
@Suite struct BauxNonLusTests {
    private func charger(_ servis: [String: (HTTPResponse.Status, String)], _ statut: String) async -> EtatAcces {
        let etat = EtatAcces()
        await etat.charger(
            residence(.plancher), avec: ServiceAPI(transport: { _ in ServeurParMethode(servis) }),
            droits: DroitsAcces(ProfilResidence(statut: statut, roles: ["résident"])))
        return etat
    }

    @Test func desBauxRefusesNeSontPasDesBauxLus() async {
        let etat = await charger(["GET /lots/mes-lots": (.ok, FixturesAcces.mesLots)], "copropriétaire_bailleur")
        #expect(etat.phase == .pret && !etat.lots.isEmpty)
        #expect(!etat.bauxLus && etat.echecDesBaux != nil, "rien lu : aucun lot vacant, et l'échec se dit")
    }

    /// La réponse retenue puis refusée : tant qu'elle manque, l'écran charge ; refusée, l'échec se dit.
    @Test func desBauxRetenusNeDisentRienPuisLeRefusSeDit() async {
        let serveur = ServeurRetenu(
            ["GET /lots/mes-lots": (.ok, FixturesAcces.mesLots)], retient: "/bailleur/mes-baux")
        let etat = EtatAcces()
        let lecture = Task {
            await etat.charger(
                residence(.plancher), avec: ServiceAPI(transport: { _ in serveur }),
                droits: DroitsAcces(ProfilResidence(statut: "copropriétaire_bailleur", roles: ["résident"])))
        }
        while !(await serveur.retenu) { await Task.yield() }
        #expect(etat.phase == .chargement && !etat.bauxLus && etat.echecDesBaux == nil)
        await serveur.refuser()
        await lecture.value
        #expect(etat.phase == .pret && !etat.bauxLus && etat.echecDesBaux != nil)
    }

    @Test func uneListeServieVideEstUnVraiVide() async {
        let etat = await charger(["GET /bailleur/mes-baux": (.ok, "[]")], "copropriétaire_bailleur")
        #expect(etat.bauxLus && etat.echecDesBaux == nil && etat.baux.isEmpty)
    }

    @Test func unBailRefuseSousLAncienContratSeDit() async {
        let etat = await charger(["GET /bailleur/mon-bail": (.internalServerError, "")], "locataire")
        guard case .illisibles = etat.locations else {
            Issue.record("l'échec doit se dire : \(etat.locations)")
            return
        }
    }
}

/// Sert comme `ServeurParMethode`, sauf la route retenue : elle attend `refuser()`, puis répond 500.
private actor ServeurRetenu: ClientTransport {
    private let serveur: ServeurParMethode
    private let route: String
    private var attente: CheckedContinuation<Void, Never>?

    init(_ servis: [String: (HTTPResponse.Status, String)], retient route: String) {
        serveur = ServeurParMethode(servis)
        self.route = route
    }

    var retenu: Bool { attente != nil }

    func refuser() { attente?.resume() }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        guard request.path?.contains(route) == true else {
            return try await serveur.send(request, body: body, baseURL: baseURL, operationID: operationID)
        }
        await withCheckedContinuation { attente = $0 }
        return (HTTPResponse(status: .internalServerError), nil)
    }
}
