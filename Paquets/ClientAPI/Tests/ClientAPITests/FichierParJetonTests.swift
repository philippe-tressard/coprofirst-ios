// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

// Une photo de `/uploads/…` lue par la TV du compte (#443) : le porteur part par l'intercepteur,
// vers l'hôte de l'installation seul, en GET, hors du préfixe `/api`.

private let installation = URL(string: "https://residence.example.com")!

@Test func laPhotoPartAvecLeJetonVersLHoteDeLInstallation() async throws {
    let transport = TransportEnregistreur(statut: .ok, corps: "octets")
    let (statut, donnees) = try await FichierParJeton.lire(
        "/uploads/tickets/41-1.jpg", installation: installation, jeton: "secret-tv", transport: transport,
        plafond: 1024)
    #expect(statut == 200)
    #expect(donnees == Data("octets".utf8))
    let (requete, base) = try #require(transport.requetes.first)
    #expect(requete.method == .get)
    #expect(requete.path == "/uploads/tickets/41-1.jpg")
    #expect(requete.headerFields[.authorization] == "Bearer secret-tv")
    #expect(base.absoluteString == "https://residence.example.com")
}

@Test func unCheminVersUnAutreHoteNePartPas() async throws {
    let transport = TransportEnregistreur(statut: .ok, corps: "")
    let ailleurs = [
        "https://ailleurs.example.net/uploads/x.jpg", "http://residence.example.com/uploads/x.jpg",
        "//ailleurs.example.net/uploads/x.jpg",
    ]
    for chemin in ailleurs {
        await #expect(throws: FichierParJeton.HorsDeLInstallation.self) {
            _ = try await FichierParJeton.lire(
                chemin, installation: installation, jeton: "secret-tv", transport: transport, plafond: 1024)
        }
    }
    #expect(transport.requetes.isEmpty)
}

@Test func unRefusRendSonStatutSansCorps() async throws {
    let transport = TransportEnregistreur(statut: .unauthorized, corps: "refus")
    let (statut, donnees) = try await FichierParJeton.lire(
        "/uploads/x.jpg", installation: installation, jeton: "secret-tv", transport: transport, plafond: 1024)
    #expect(statut == 401)
    #expect(donnees.isEmpty)
}
