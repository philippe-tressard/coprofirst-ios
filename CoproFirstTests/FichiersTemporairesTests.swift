// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Ce que l'app écrit dans le dossier temporaire part avec la session, par la porte commune
// (`oublierCeQuiEstGarde`). `scripts/regles-depot.sh` refuse d'écrire hors de cette liste.

@Suite(.serialized) struct FichiersTemporairesTests {
    /// Une adresse à ce test seul : rien du Trousseau ni du marque-page d'un autre.
    private let installation = Installation(
        adresse: URL(string: "https://temporaires.test")!, nom: "Résidence", aUnLogo: false)

    private func service(_ magasin: MagasinDeTest) -> ServiceAPI {
        ServiceAPI(
            transport: { _ in
                ServeurParMethode([
                    "GET /auth/me/telemetrie": (.ok, #"{"evenements": [{"page": "/faq"}]}"#),
                    "POST /auth/logout": (.ok, "{}"),
                ])
            }, lectures: magasin.magasin())
    }

    @Test func lExportSePartagePuisPartAvecLaSession() async throws {
        let magasin = MagasinDeTest()
        defer { magasin.nettoyer() }
        let service = service(magasin)

        let export = try await service.exporterTelemetrie(installation)
        // Ce que la feuille de partage reçoit : un fichier lisible, sous son nom.
        let servi = try JSONSerialization.jsonObject(with: Data(contentsOf: export)) as? [String: Any]
        #expect((servi?["evenements"] as? [Any])?.count == 1)
        #expect(export.lastPathComponent == "mes-donnees-telemetrie.json")

        #expect(await service.deconnecter(installation))
        #expect(!FileManager.default.fileExists(atPath: export.path()))
    }

    @Test func unServeurInjoignableNEmpechePasLeMenage() async throws {
        let magasin = MagasinDeTest()
        defer { magasin.nettoyer() }
        let export = try await service(magasin).exporterTelemetrie(installation)

        let coupe = ServiceAPI(transport: { _ in ServeurParMethode([:]) }, lectures: magasin.magasin())
        #expect(await !coupe.deconnecter(installation), "le serveur n'a pas répondu")
        #expect(!FileManager.default.fileExists(atPath: export.path()))
    }
}
