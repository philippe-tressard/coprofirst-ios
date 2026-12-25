// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les pastilles de la cloche (#809, contrat 4.17.0).

private func servie(_ id: Int, _ extra: String = "") -> String {
    #"{"id": \#(id), "type": "ticket", "titre": "T", "corps": "C", "lue": false, "urgente": false,"#
        + #" "cree_le": "2026-12-25T09:00:00""# + extra + "}"
}

private func cloche(_ corps: String) async throws -> [NotificationRecue] {
    try await ServiceAPI(transport: { _ in TransportFixe(corps: corps) }).notifications(ServiceSimule.residence)
}

@Test func lesPastillesServiesSuiventLeurAlerte() async throws {
    let pastilles = #", "etiquettes": [{"texte": "Bât. A", "teinte": "badge-gray"}]"#
    let lues = try await cloche("[\(servie(1)), \(servie(2, pastilles))]")
    #expect(lues.first { $0.id == 1 }?.etiquettes == nil, "une installation plus ancienne n'en sert pas")
    #expect(lues.first { $0.id == 2 }?.etiquettes == [.init(texte: "Bât. A", teinte: "badge-gray")])
}

private func alerte(urgente: Bool, _ etiquettes: [NotificationRecue.Etiquette]?) -> NotificationRecue {
    NotificationRecue(
        id: 1, type: "ticket", titre: "T", corps: "", lue: false, urgente: urgente, creeLe: .now, lien: nil,
        etiquettes: etiquettes)
}

/// « Urgent » ne se dit qu'une fois : servi avec le dossier, ou posé par l'app quand il manque.
@Test func urgentNeSeDitQuUneFois() {
    let rouge = NotificationRecue.Etiquette(texte: "Urgent", teinte: "badge-red")
    let lieu = NotificationRecue.Etiquette(texte: "Bât. A", teinte: "badge-gray")
    #expect(alerte(urgente: true, [rouge, lieu]).pastilles == [rouge, lieu])
    #expect(alerte(urgente: true, [lieu]).pastilles.count == 2)
    #expect(alerte(urgente: true, nil).pastilles.map(\.teinte) == ["badge-red"])
    #expect(alerte(urgente: false, nil).pastilles.isEmpty)
}
