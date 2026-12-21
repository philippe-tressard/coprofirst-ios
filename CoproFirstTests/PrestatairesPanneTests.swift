// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Une liste illisible n'éteint que son onglet (#726) : les fiches, les contrats et les
// équipements se lisent chacun pour soi, et le chemin du champ en cause va au journal.

/// Un service dont chaque lecture réussit ou échoue au choix du test.
private struct ServiceEnPanne: ServicePrestataires {
    var fiches: Result<[Prestataire], ErreurService> = .success([])
    var engagements: Result<[Contrat], ErreurService> = .success([])

    func prestataires(_ installation: Installation, archives: Bool) async throws -> [Prestataire] { try fiches.get() }
    func contrats(_ installation: Installation, archives: Bool) async throws -> [Contrat] { try engagements.get() }
    func equipements(_ installation: Installation) async throws -> [Equipement] {
        [Equipement(code: "ascenseur", libelle: "Ascenseur", ordre: 1)]
    }
    func interventions(de prestataire: Int, dans installation: Installation) async throws -> [ExerciceAvis] { [] }
    func affairesANoter(de prestataire: Int, dans installation: Installation) async throws -> [AffaireANoter] { [] }
    func noter(_ envoi: EnvoiAvis, dans installation: Installation) async throws {}
    func corriger(_ avis: Int, _ envoi: EnvoiAvis, dans installation: Installation) async throws {}
    func retirer(_ avis: Int, dans installation: Installation) async throws {}
    func documents(contrat: Int, dans installation: Installation) async throws -> [DocumentContrat] { [] }
    func compteurs(_ installation: Installation) async throws -> [Compteur] { [] }
    func releves(_ typeCompteur: String, dans installation: Installation) async throws -> [Releve] { [] }
}

private let residence = Installation(
    adresse: URL(string: "https://residence.example.com")!, nom: "Résidence", aUnLogo: false)
private let fiche = Prestataire(id: 1, nom: "Entreprise", specialite: "ascenseur")
private let contrat = Contrat(
    id: 1, prestataireId: 1, libelle: "Entretien", typeEquipement: "ascenseur", dateDebut: "2024-01-01")

@Test func desContratsIllisiblesNeVidentQueLOngletContrats() async throws {
    let service = ServiceEnPanne(fiches: .success([fiche]), engagements: .failure(.inattendue(0)))
    let donnees = try await DonneesPrestataires.lire(residence, service: service)
    #expect(donnees.prestataires == [fiche], "l'onglet Prestataires reste servi")
    #expect(donnees.contratsEnPanne == .inattendue(0))
    #expect(donnees.prestatairesEnPanne == nil)
    #expect(donnees.equipements.count == 1, "Consommations et les équipements n'en dépendent pas")
}

@Test func desFichesIllisiblesNeVidentQueLOngletPrestataires() async throws {
    let service = ServiceEnPanne(fiches: .failure(.inattendue(0)), engagements: .success([contrat]))
    let donnees = try await DonneesPrestataires.lire(residence, service: service)
    #expect(donnees.contrats == [contrat])
    #expect(donnees.prestatairesEnPanne == .inattendue(0))
    #expect(donnees.contratsEnPanne == nil)
}

@Test func deuxListesIllisiblesGardentLaPageEtSesEquipements() async throws {
    let service = ServiceEnPanne(fiches: .failure(.inattendue(0)), engagements: .failure(.inattendue(0)))
    let donnees = try await DonneesPrestataires.lire(residence, service: service)
    #expect(donnees.prestatairesEnPanne != nil && donnees.contratsEnPanne != nil)
    #expect(donnees.equipements.count == 1, "Consommations reste atteignable : sa lecture est la sienne")
}

@Test func uneCauseDeTransportSurLesDeuxListesRendLEchecDeLEcran() async {
    let service = ServiceEnPanne(fiches: .failure(.horsLigne), engagements: .failure(.horsLigne))
    await #expect(throws: ErreurService.horsLigne) {
        try await DonneesPrestataires.lire(residence, service: service)
    }
}

@Test func uneListeEnPanneDeTransportEtUneIllisibleRendentLEchecDeTransport() async {
    let service = ServiceEnPanne(fiches: .failure(.inattendue(0)), engagements: .failure(.sessionExpiree))
    await #expect(throws: ErreurService.sessionExpiree) {
        try await DonneesPrestataires.lire(residence, service: service)
    }
}

@Test func uneSeuleListeEnPanneDeTransportDegradeSonOnglet() async throws {
    let service = ServiceEnPanne(fiches: .success([fiche]), engagements: .failure(.injoignable))
    let donnees = try await DonneesPrestataires.lire(residence, service: service)
    #expect(donnees.contratsEnPanne == .injoignable)
    #expect(donnees.prestataires == [fiche])
}

@Test func leCheminDuChampIllisibleSeNommeSansSaValeur() {
    struct Cle: CodingKey {
        var stringValue: String
        var intValue: Int?
        init(stringValue: String) { self.stringValue = stringValue }
        init(intValue: Int) { self.intValue = intValue; stringValue = "\(intValue)" }
    }
    let chemin: [any CodingKey] = [Cle(stringValue: "contacts"), Cle(intValue: 2)]
    let manquant = DecodingError.keyNotFound(
        Cle(stringValue: "nom_affiche"), .init(codingPath: chemin, debugDescription: "valeur-secrete"))
    #expect(DiagnosticDecodage.chemin(manquant) == "contacts[2].nom_affiche")
    let mauvais = DecodingError.typeMismatch(
        Int.self, .init(codingPath: [Cle(intValue: 0), Cle(stringValue: "id")], debugDescription: "x"))
    #expect(DiagnosticDecodage.chemin(mauvais) == "[0].id")
    #expect(DiagnosticDecodage.chemin(URLError(.timedOut)) == nil, "une erreur de réseau n'a pas de champ")
}

@Test func seuleUneReponseIllisibleSeLitCommeTelle() {
    #expect(ErreurService.inattendue(0).estIllisible)
    #expect(!ErreurService.inattendue(500).estIllisible, "un statut serveur n'est pas une réponse illisible")
    #expect(!ErreurService.horsLigne.estIllisible)
}
