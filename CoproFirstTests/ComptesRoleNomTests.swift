// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// #859 : le mot de passe pour un rôle « sous preuve », et le nouveau nom à confirmer
// (contrat 4.34.0, coprofirst#4264). Personnes inventées : `FixturesUtilisateursAdmin`.

/// Garde chaque corps envoyé ; répond un refus, qui suffit à lire ce qui est parti.
private final class CorpsGardes: ClientTransport, @unchecked Sendable {
    var corps: [[String: Any]] = []
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        if let body {
            let octets = try await Data(collecting: body, upTo: 4096)
            corps.append((try JSONSerialization.jsonObject(with: octets) as? [String: Any]) ?? [:])
        }
        return (HTTPResponse(status: .badRequest), nil)
    }
}

private func envoyes(
    _ geste: (ServiceAPI) async throws -> Void
) async throws -> [String: Any] {
    let serveur = CorpsGardes()
    await #expect(throws: (any Error).self) { try await geste(ServiceAPI(transport: { _ in serveur })) }
    return try #require(serveur.corps.last)
}

private let installation = ServiceSimule.residence

@Test func leMotDePassePartAvecLeRoleDonne() async throws {
    let corps = try await envoyes {
        try await $0.changerRole(13, role: "admin", geste: .ajouter, motDePasse: "essai", dans: installation)
    }
    #expect(Set(corps.keys) == ["role", "mot_de_passe_actuel"])
    #expect(corps["mot_de_passe_actuel"] as? String == "essai")
}

/// Sans mot de passe (autre rôle, ou installation antérieure), et pour un retrait : la requête d'avant.
@Test(arguments: [(GesteRole.ajouter, String?.none), (.retirer, "essai"), (.retirer, nil)])
func rienNAccompagneLesAutresGestesDeRole(geste: GesteRole, motDePasse: String?) async throws {
    let corps = try await envoyes {
        try await $0.changerRole(13, role: "admin", geste: geste, motDePasse: motDePasse, dans: installation)
    }
    #expect(Set(corps.keys) == ["role"])
}

/// Le serveur agit sur TOUT champ présent (`societe` compris) : le nom confirmé part seul.
@Test func leNomConfirmePartSeul() async throws {
    let corps = try await envoyes { try await $0.confirmerNom(12, dans: installation) }
    #expect(Set(corps.keys) == ["nom_confirme"])
    #expect(corps["nom_confirme"] as? Bool == true)
}

@Test func lAncienNomEtLesRolesSousPreuveSeLisentDuCorps() throws {
    let comptes = try FixturesUtilisateursAdmin.lus()
    #expect(comptes.first { $0.id == 12 }?.ancienNom == "Dominique EXEMPLE")
    #expect(comptes.first { $0.id == 13 }?.ancienNom == nil)
    let alix = try #require(comptes.first { $0.id == 13 })
    #expect(alix.rolesSousPreuve == ["admin", "operateur"])
    #expect(alix.demandeMotDePasse(GesteDeRole(role: "admin", geste: .ajouter)))
    #expect(!alix.demandeMotDePasse(GesteDeRole(role: "admin", geste: .retirer)), "jamais au retrait")
    #expect(!alix.demandeMotDePasse(GesteDeRole(role: "conseil_syndical", geste: .ajouter)))
}

/// Une installation antérieure ne sert ni l'un ni l'autre : l'écran reste celui d'avant.
@Test func sansCesChampsRienNeChange() throws {
    let comptes = try FixturesUtilisateursAdmin.lus()
    let generes = try Relecture.generee(
        [Components.Schemas.UtilisateurAdminRead].self, json: FixturesUtilisateursAdmin.utilisateurs)
    let anciens = UtilisateurAdmin.lus(generes, corps: nil)
    #expect(anciens.map(\.id) == comptes.map(\.id))
    #expect(anciens.allSatisfy { $0.ancienNom == nil && $0.rolesSousPreuve.isEmpty })
    #expect(anciens.allSatisfy { compte in compte.gestesRoles.allSatisfy { !compte.demandeMotDePasse($0) } })
}

@MainActor
@Test func leNomConfirmeDisparaitDeLaListe() async throws {
    let (etat, service) = (EtatUtilisateursAdmin(), ServiceSimule())
    await etat.charger(service, installation)
    let dominique = try #require(etat.compte(12))
    _ = try await etat.confirmerNom(dominique, service, installation)
    #expect(etat.compte(12)?.ancienNom == nil)
}
