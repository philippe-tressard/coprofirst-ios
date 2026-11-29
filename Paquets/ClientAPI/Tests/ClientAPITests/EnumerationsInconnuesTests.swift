// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import ClientAPI

/// Une installation plus récente que l'app peut servir une valeur d'énumération qu'elle ne
/// connaît pas encore : la réponse ENTIÈRE doit se lire quand même (#444, pendant de
/// coprofirst-android#424). Un champ facultatif (le rattachement d'une carte du Fil) et un
/// champ requis (le type d'une pièce jointe).
private let fil = #"""
{"delai_recent_jours":7,"items":[
 {"type":"ticket","date":"2026-11-28T09:30:00Z","titre":"Connu","rattachement":"echeance"},
 {"type":"ticket","date":"2026-11-28T09:30:00Z","titre":"Inconnu","rattachement":"consigne"}]}
"""#

@Test func unRattachementInconnuNeFaitPasTomberLeFil() async throws {
    let client = ClientCoproFirst.client(
        installation: URL(string: "https://demo.coprofirst.fr")!,
        transport: TransportEnregistreur(statut: .ok, corps: fil))
    let items = try await client.getFlux().ok.body.json.items ?? []
    #expect(items.map(\.titre) == ["Connu", "Inconnu"])
    // La valeur connue se lit TYPÉE ; l'inconnue garde sa chaîne, sans valeur typée.
    #expect(items[0].rattachement?.value1 == .echeance)
    #expect(items[1].rattachement?.value1 == nil)
    #expect(items[1].rattachement?.value2 == "consigne")
}

@Test func unTypeDePieceInconnuNeFaitPasTomberLaReponse() throws {
    let corps = Data(#"{"url":"/uploads/a","nom":"a","type":"video"}"#.utf8)
    let piece = try JSONDecoder().decode(Components.Schemas.PieceJointeRecue.self, from: corps)
    #expect(piece.nom == "a")
    #expect(piece._type.value1 == nil)
    #expect(piece._type.value2 == "video")
    let image = Data(#"{"url":"/uploads/b","nom":"b","type":"image"}"#.utf8)
    #expect(try JSONDecoder().decode(Components.Schemas.PieceJointeRecue.self, from: image)._type.value1 == .image)
}

@Test func laValeurServieSeLitEnChaineEtSeuleUneConnueSEnvoie() throws {
    let corps = Data(#"{"url":"/uploads/a","nom":"a","type":"video"}"#.utf8)
    let inconnue = try JSONDecoder().decode(Components.Schemas.PieceJointeRecue.self, from: corps)._type
    #expect(inconnue.brute == "video")
    #expect(Components.Schemas.StatutAnnonce.connue(.vendu).brute == "vendu")
    #expect(Components.Schemas.StatutAnnonce(connue: "vendu")?.value1 == .vendu)
    #expect(Components.Schemas.StatutAnnonce(connue: "troque") == nil)
}

@Test func uneValeurConnueSEnvoieEnChaineNue() throws {
    let corps = Components.Schemas.AnnonceStatutUpdate(statut: .connue(.vendu))
    #expect(String(decoding: try JSONEncoder().encode(corps), as: UTF8.self) == #"{"statut":"vendu"}"#)
}
