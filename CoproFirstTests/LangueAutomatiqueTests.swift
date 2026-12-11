// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// « Automatique » au Profil (#546, lot 6 de coprofirst#3301) : aucun choix, l'appareil décide —
// ici (`Langue.effective`) et au serveur (`Accept-Language`, la langue appliquée).

/// Un serveur qui garde la dernière requête et son corps. Sa réponse n'est pas le profil que
/// sert PATCH /auth/me : ces tests jugent ce qui PART, pas ce qui revient.
private final class Enregistreur: ClientTransport, @unchecked Sendable {
    var requete: HTTPRequest?
    var corps: Data?
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        requete = request
        if let body { corps = try await Data(collecting: body, upTo: 4096) }
        return (HTTPResponse(status: .noContent), nil)
    }
}

@Test func automatiqueVientDAbordPuisChaqueLangueEmbarquee() {
    #expect(ChoixLangue.offerts == [.automatique, .langue(.fr), .langue(.en)])
    #expect(ChoixLangue.offerts.map(\.code) == ["auto", "fr", "en"], "les codes du site (ChoixLangue.svelte)")
    #expect(ChoixLangue.automatique.signe == "🌐" && ChoixLangue.langue(.fr).signe == "🇫🇷")
    #expect(ChoixLangue.automatique.nom == "Automatique", "dans la langue appliquée : le français des tests")
    #expect(ChoixLangue.langue(.en).nom == "English", "le nom d'une langue ne se traduit pas")
}

@Test func ceQuiEstCocheEstLeChoixDuCompteSinonAutomatique() {
    #expect(ChoixLangue(servi: nil) == .automatique, "rien choisi")
    #expect(ChoixLangue(servi: "") == .automatique, "« » : rien choisi (choix_a_enregistrer)")
    #expect(ChoixLangue(servi: "fr") == .langue(.fr), "un compte qui a choisi le français le garde")
    #expect(ChoixLangue(servi: "en") == .langue(.en))
    #expect(ChoixLangue(servi: "de") == .automatique, "une langue que l'app n'embarque pas")
}

@Test func automatiqueEnvoieAucunChoixEtLAppareilDecide() async throws {
    let enregistreur = Enregistreur()
    let service = ServiceAPI(transport: { _ in enregistreur })
    _ = try? await service.choisirLangue(nil, dans: ServiceSimule.residence)
    let corps = try #require(enregistreur.corps)
    let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
    #expect(envoye["langue"] as? String == "", "« Automatique » part en \"\", jamais « auto »")
    _ = try? await service.choisirLangue(.en, dans: ServiceSimule.residence)
    let corpsAnglais = try #require(enregistreur.corps)
    let anglais = try #require(try JSONSerialization.jsonObject(with: corpsAnglais) as? [String: Any])
    #expect(anglais["langue"] as? String == "en")
    #expect(Langue.effective(choix: "") == Langue.deLAppareil)
}

@Test func chaqueRequeteDitLaLangueAppliquee() async throws {
    let enregistreur = Enregistreur()
    _ = try? await ServiceAPI(transport: { _ in enregistreur }).choisirLangue(nil, dans: ServiceSimule.residence)
    #expect(enregistreur.requete?.headerFields[.acceptLanguage] == "fr-FR", "la langue appliquée des tests")
    #expect(Langue.en.enTete == "en-GB" && Langue.fr.enTete == "fr-FR")

    let anglaise = PoserLaLangue(langue: { .en })
    let (reponse, _) = try await anglaise.intercept(
        HTTPRequest(method: .get, scheme: "https", authority: "demo.test", path: "/api/langue"), body: nil,
        baseURL: URL(string: "https://demo.test")!, operationID: "langue"
    ) { requete, _, _ in
        #expect(requete.headerFields[.acceptLanguage] == "en-GB", "un compte Automatique sur un appareil anglais")
        return (HTTPResponse(status: .ok), nil)
    }
    #expect(reponse.status == .ok)
}
