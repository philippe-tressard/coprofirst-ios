// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Le registre d'un élément du Fil (#442) : SERVI (`FluxItem.registre`, contrat 2.17.0,
/// coprofirst#3169), lu par `ElementDuFil(item:)` — la lecture de l'iPhone et de la TV du
/// compte —, jamais recomposé des badges ni de l'état.
private func carte(
    _ type: String, registre: String?, badges: String = "[]", meta: String = "null"
) throws -> ElementDuFil {
    let servi = registre.map { #", "registre": "\#($0)""# } ?? ""
    let json = #"""
        {"type": "\#(type)", "id": "41", "date": "2026-11-30T09:00:00", "titre": "Fuite",
         "detail": null, "badges": \#(badges), "meta": \#(meta)\#(servi)}
        """#
    return ElementDuFil(item: try Relecture.generee(Components.Schemas.FluxItem.self, json: json))
}

/// Le serveur décide : une affaire au badge « urgent » qu'il range au fil reste au fil, une
/// affaire sans badge qu'il dit urgente l'est.
@Test func leRegistreServiPrimeSurLesBadges() throws {
    let auFil = try carte("ticket_ouvert", registre: "fil", badges: #"["urgent"]"#)
    #expect(auFil.registre == .fil && !auFil.urgent && !auFil.lisereRouge)
    let urgente = try carte("ticket_ouvert", registre: "urgent")
    #expect(urgente.registre == .urgent && urgente.urgent && urgente.lisereRouge)
    #expect(try carte("point_conseil", registre: "epingle").registre == .epingle)
}

/// Une actualité urgente dit « Urgent » et garde sa carte ordinaire : le liseré rouge ne marque
/// que la carte d'une affaire (`FluxCard` du site). Close, le serveur la sert au fil : l'app ne
/// relit ni `meta.urgente` ni `meta.statut`.
@Test func uneActualiteUrgenteNaPasDeLisere() throws {
    let actualite = try carte("publication", registre: "urgent")
    #expect(actualite.urgent && !actualite.lisereRouge)
    let close = try carte("publication", registre: "fil", meta: #"{"urgente": true, "statut": "resolu"}"#)
    #expect(!close.urgent)
}

/// Un registre absent ou qu'une installation plus récente ajouterait : l'élément reste au fil —
/// l'app n'invente pas une urgence, et la réponse entière se lit (énumération ouverte, #444).
@Test func unRegistreAbsentOuInconnuResteAuFil() throws {
    #expect(try carte("ticket_ouvert", registre: nil, badges: #"["urgent"]"#).registre == .fil)
    #expect(try carte("ticket_ouvert", registre: "a_la_une").registre == .fil)
}

/// Le Fil de démo sert ses registres comme le serveur : l'iPhone et la TV les lisent au même
/// endroit (`Apercu.fil`), une seule table.
@Test func leFilDeDemoSertSesRegistres() {
    let parRegistre = Dictionary(grouping: Apercu.fil, by: \.registre).mapValues { $0.map(\.id) }
    #expect(parRegistre[.urgent] == ["ticket_ouvert:41"])
    #expect(Set(parRegistre[.epingle] ?? []) == ["publication:12", "point_conseil:2"])
}

@Test func uneRubriqueInconnueGardeLeLibelleDeRepli() throws {
    #expect(try carte("type_inconnu", registre: "fil").nature.libelle == NatureDuFil.inconnue.libelle)
}
