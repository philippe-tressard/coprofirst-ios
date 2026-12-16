// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

@testable import CoproFirst
import Foundation
import Testing

// Le nombre de documents d'un contrat (`nb_documents`, contrat 3.9.0, coprofirst#3483, #636), lu
// par le type généré depuis le plancher v3.153.2 (#638). Servi, la carte ne lit plus la liste
// qu'au dépliage ; absent ou `null` (le champ reste facultatif au contrat), elle la lit à
// l'ouverture, comme avant.

private let residence = Installation(
    adresse: URL(string: "https://contrats.test")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

private func contrat(_ id: Int, _ extra: String = "") -> String {
    #"{"id": \#(id), "copropriete_id": 1, "prestataire_id": 1, "type_equipement": "ascenseur", "#
        + #""libelle": "Contrat \#(id)", "date_debut": "2024-01-01", "actif": true\#(extra)}"#
}

private func contrats(_ route: String, _ corps: String, archives: Bool = false) async throws -> [Contrat] {
    let servi = ServiceAPI(transport: { _ in TransportParRoute(corps: [route: corps]) })
    return try await servi.contrats(residence, archives: archives)
}

@Test func leNombreDeDocumentsSeLitTelQueServi() async throws {
    let lus = try await contrats(
        "/prestataires/contrats",
        "[\(contrat(1, #", "nb_documents": 2"#)), \(contrat(2, #", "nb_documents": 0"#)), \(contrat(3))]")
    #expect(lus.map(\.nbDocuments) == [2, 0, nil], "servi, zéro, absent")
    let archives = try await contrats(
        "/prestataires/contrats/archives", "[\(contrat(7, #", "nb_documents": 3"#))]", archives: true)
    #expect(archives.map(\.nbDocuments) == [3])
}

@Test func unNombreAbsentOuNulResteInconnu() async throws {
    let lus = try await contrats("/prestataires/contrats", "[\(contrat(1)), \(contrat(2, #", "nb_documents": null"#))]")
    #expect(lus.map(\.nbDocuments) == [nil, nil])
}

@Test func laListeSeLitAuDepliageQuandLeNombreEstServi() throws {
    var lu = try #require(try FixturesPrestataires.contratsLus().first { $0.id == 1 })
    #expect(lu.nbDocuments == 1, "l'API simulée le sert")
    #expect(!lu.lireLesDocuments(deplie: false), "replié : la capsule lit le nombre servi")
    #expect(lu.lireLesDocuments(deplie: true))
    lu.nbDocuments = 0
    #expect(!lu.lireLesDocuments(deplie: true), "0 annoncé : aucune requête")
    lu.nbDocuments = nil
    #expect(lu.lireLesDocuments(deplie: false), "sans nombre servi : la lecture d'avant, à l'ouverture")
}

/// Une lecture qui échoue ne contredit pas le nombre servi : ni « Aucun document », ni une roue
/// sans fin (#636, revue de code).
@Test func uneLectureEchoueeGardeLeNombreServi() {
    let piece = DocumentContrat(id: 1, titre: "Contrat signé", fichierNom: "contrat.pdf")
    #expect(AffichageDesDocuments([piece], nombre: 1, echec: false) == .liste([piece]))
    #expect(AffichageDesDocuments(nil, nombre: 2, echec: false) == .enLecture)
    #expect(AffichageDesDocuments(nil, nombre: 2, echec: true) == .rien, "le nombre servi reste dit")
    #expect(AffichageDesDocuments([], nombre: 0, echec: false) == .aucun)
    #expect(AffichageDesDocuments(nil, nombre: nil, echec: true) == .aucun, "sans nombre servi : comme avant")
}
