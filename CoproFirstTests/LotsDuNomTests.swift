// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les lots que le nom ne suffit pas à attribuer (coprofirst#4231, #873) : proposés, jamais cochés d'avance, et
// rien de neuf ne part vers un serveur plus ancien.

private func residence(_ contrat: VersionContrat = .lotsDuNom) -> Installation {
    Installation(
        adresse: URL(string: "https://lots.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func objet(_ octets: Data?) throws -> [String: Any] {
    let lus = try #require(octets)
    return try #require(try JSONSerialization.jsonObject(with: lus) as? [String: Any])
}

@MainActor
@Suite struct LotsDuNomTests {
    private let service = ServiceSimule(delai: .zero)

    private func lots(_ compte: Int) throws -> LotsDuNomDuCompte {
        try #require(LotsDuNomDuCompte(compte: compte, service: service, installation: residence()))
    }

    @Test func unServeurPlusAncienNeSeDemandePas() {
        let _: any ServiceLotsDuNom = ServiceAPI()
        for contrat in [VersionContrat.plancher, .departsDuConseil] {
            #expect(LotsDuNomDuCompte(compte: 501, service: service, installation: residence(contrat)) == nil)
        }
    }

    @Test func aucunLotNEstCocheDAvance() async throws {
        let lus = try lots(501)
        #expect(lus.montres == nil && lus.vide, "pas encore lus : la validation ne dit rien au serveur")
        await lus.lire()
        #expect(lus.lus?.lots.map(\.id) == [81, 82] && lus.retenus.isEmpty && !lus.vide)
        #expect(lus.montres == [], "montrés, aucun retenu : le conseil l'a dit")
        #expect(lus.lus?.homonyme == false)
        #expect(lus.lus?.porteurs.first?.lesLots == "Logement 12 (lot 12), Parking (lot 44)")
    }

    @Test func unHomonymeSeDit() async throws {
        let lus = try lots(503)
        await lus.lire()
        #expect(lus.lus?.homonyme == true)
        #expect(lus.lus?.porteurs.first?.lesLots == TextesFiches.aucunLot)
    }

    @Test func rattacherNeGardeQueCeQuiResteALireEtACocher() async throws {
        let lus = try lots(501)
        await lus.lire()
        lus.retenus = [82]
        try await lus.rattacher()
        #expect(lus.lus?.lots.map(\.id) == [81] && lus.retenus.isEmpty && !lus.enCours)
        lus.retenus = [99]
        await #expect(throws: ErreurService.self) { try await lus.rattacher() }
        #expect(lus.lus?.lots.map(\.id) == [81] && !lus.enCours, "un refus ne change rien")
    }

    @Test func uneLectureRateeSeDitEtNEnvoieRien() async throws {
        let api = ServiceAPI(transport: { _ in ServeurParMethode([:]) })
        let lus = try #require(LotsDuNomDuCompte(compte: 501, service: api, installation: residence()))
        await lus.lire()
        #expect(lus.erreur == TextesArrivee.lotsDuNomIllisibles && !lus.vide && lus.montres == nil)
    }

    @Test func confirmerEnvoieLeCorpsDuContrat() async throws {
        let route = "POST /admin/utilisateurs/11/lots-du-nom/confirmer"
        let serveur = ServeurParMethode([route: (.ok, FixturesLotsDuNom.surLaFiche)])
        let restants = try await ServiceAPI(transport: { _ in serveur })
            .confirmer(lotsDuNom: [84], duCompte: 11, dans: residence())
        #expect(try objet(serveur.corps(de: route))["import_ids"] as? [Int] == [84])
        #expect(restants.lots == [LotPropose(id: 84, nomDuLot: "Cave (lot 26)", nomDuFichier: "EXEMPLE")])
    }

    /// `import_ids` absent, vide ou rempli sont trois réponses : pas montrés, aucun, ceux-là.
    @Test func laValidationEnvoieLesLotsQuElleAMontres() async throws {
        let route = "POST /admin/comptes/501/traiter"
        for (retenus, attendus) in [(nil, nil), ([], []), ([81], [81])] as [([Int]?, [Int]?)] {
            let serveur = ServeurParMethode([route: (.ok, FixturesComptesCS.validation)])
            _ = try await ServiceAPI(transport: { _ in serveur })
                .traiterCompte(501, valider: true, lotsDuNom: retenus, dans: residence())
            let corps = try objet(serveur.corps(de: route))
            #expect(corps["action"] as? String == "valider")
            #expect(corps["import_ids"] as? [Int] == attendus)
            #expect(corps.keys.contains("import_ids") == (retenus != nil))
        }
    }
}
