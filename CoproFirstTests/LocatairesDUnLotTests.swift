// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Deux locataires sur un même lot, et qui s'est suivi sur chaque lot (coprofirst#4323, #887).

private func residence(_ contrat: VersionContrat = .secondsLocataires) -> Installation {
    Installation(
        adresse: URL(string: "https://locataires.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func corps(_ serveur: ServeurParMethode, _ route: String) throws -> [String: String] {
    let octets = try #require(serveur.corps(de: route))
    return try #require(try JSONSerialization.jsonObject(with: octets) as? [String: String])
}

@Suite struct LocatairesDUnLotTests {
    @Test func laPorteSOuvreALaVersionQuiSertLesRoutes() {
        #expect(residence().sert(.secondsLocataires))
        #expect(!residence(.plancher).sert(.secondsLocataires))
    }

    @Test func leCompteAValiderFermeLesGestes() throws {
        let cas = try FixturesLocatairesDUnLot.secondsLus()
        #expect(cas.map(\.gestesOuverts) == [true, false, true])
        #expect(cas.map(\.aDecider) == [true, true, false])
    }

    /// Seul un locataire qui tient des lots peut être dit parti.
    @Test func leDepartNeProposeQueQuiTientDesLots() throws {
        let cas = try FixturesLocatairesDUnLot.secondsLus()
        #expect(cas[0].partisPossibles.map(\.nom) == ["Dominique EXEMPLE", "Sacha EXEMPLE"])
        #expect(cas[1].partisPossibles.map(\.nom) == ["Camille EXEMPLE"])
    }

    /// L'ancien s'il peut partir, sinon personne : le nouveau n'est jamais coché d'office.
    @Test func leNouveauNestJamaisRetenuDOffice() {
        let avecLot = LocataireDUnLot(ref: "compte:1", nom: "Alix EXEMPLE", lots: ["Cave (lot 2)"])
        let sansLot = LocataireDUnLot(ref: "compte:2", nom: "Sacha EXEMPLE")
        func retenu(_ ancien: LocataireDUnLot, _ nouveau: LocataireDUnLot) -> String? {
            SecondLocataire(ancien: ancien, nouveau: nouveau, hypothese: "a_confirmer", lots: []).partiRetenu
        }
        #expect(retenu(avecLot, sansLot) == "compte:1")
        #expect(retenu(sansLot, avecLot) == nil)
        #expect(retenu(sansLot, sansLot) == nil)
    }

    @Test func leLieuDitQuiAConfirme() throws {
        let cas = try FixturesLocatairesDUnLot.secondsLus()
        #expect(TextesLocatairesDUnLot.lieu(cas[0]).hasPrefix("Logement 12 (lot 12)"))
        #expect(TextesLocatairesDUnLot.lieu(cas[0]).hasSuffix("Alix MODÈLE"))
        #expect(TextesLocatairesDUnLot.lieu(cas[2]).hasSuffix("par Basile DURAND"))
        #expect(TextesLocatairesDUnLot.situation(cas[1].ancien).hasSuffix("sans compte"))
        #expect(TextesLocatairesDUnLot.situation(cas[1].nouveau).hasSuffix("compte à valider"))
    }

    @Test func unPassageDitCeQuOnSaitDeSesDates() throws {
        let lots = try FixturesLocatairesDUnLot.successifsLus()
        let passages = lots.flatMap(\.locataires).map(TextesLocatairesDUnLot.passage)
        #expect(passages[0].contains("depuis le 03/01/2027"))
        #expect(passages[1].contains("du 01/09/2023 au 31/12/2026"))
        #expect(passages[2].contains("jusqu’au 28/02/2025"))
    }

    @Test func leDepartEnvoieQuiEstPartiEtQuand() async throws {
        let route = "POST /admin/seconds-locataires/depart"
        let serveur = ServeurParMethode([route: (.ok, "[]")])
        let cas = try #require(try FixturesLocatairesDUnLot.secondsLus().first)
        let jour = try #require(FormatsDuSite.lire("2027-01-02T12:00:00Z"))
        let restants = try await ServiceAPI(transport: { _ in serveur })
            .depart(de: cas.ancien, le: jour, cas, dans: residence())
        #expect(restants.isEmpty)
        #expect(
            try corps(serveur, route)
                == ["ancien": "compte:21", "nouveau": "compte:22", "parti": "compte:21", "date_sortie": "2027-01-02"])
    }

    @Test func leMemeFoyerEnvoieLesDeuxLocataires() async throws {
        let route = "POST /admin/seconds-locataires/meme-foyer"
        let serveur = ServeurParMethode([route: (.ok, FixturesLocatairesDUnLot.seconds)])
        let cas = try #require(try FixturesLocatairesDUnLot.secondsLus().first)
        _ = try await ServiceAPI(transport: { _ in serveur }).memeFoyer(cas, dans: residence())
        #expect(try corps(serveur, route) == ["ancien": "compte:21", "nouveau": "compte:22"])
    }

    /// Le faux serveur : un même foyer quitte ce qui attend, un départ quitte la liste ; un cas changé refuse.
    @Test func leFauxServeurAppliqueLesGestes() async throws {
        let service = ServiceSimule(delai: .zero)
        let cas = try await service.secondsLocataires(residence())
        let apres = try await service.memeFoyer(cas[0], dans: residence())
        #expect(apres.map(\.aDecider) == [false, true, false])
        await #expect(throws: ErreurService.self) { _ = try await service.memeFoyer(cas[0], dans: residence()) }
        let reste = try await service.depart(de: cas[1].ancien, le: .now, cas[1], dans: residence())
        #expect(reste.map(\.id) == [cas[0].id, cas[2].id])
    }
}
