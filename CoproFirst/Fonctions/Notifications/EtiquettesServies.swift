// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les pastilles de la cloche, lues une à une (`etiquettes` de `NotificationRead`,
/// coprofirst#4053, #809 ; `LUS_UN_A_UN`) : relues dans le corps servi (`CorpsServi.garder`).
struct EtiquettesServies: Sendable {
    private let parId: [Int: [NotificationRecue.Etiquette]]

    /// Le corps de GET /notifications ; illisible : aucune pastille.
    init(corps: Data?) {
        let relues = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relues.compactMap { lue in lue.id.flatMap { id in lue.etiquettes.map { (id, $0) } } },
            uniquingKeysWith: { premiere, _ in premiere })
    }

    func poser(sur liste: [NotificationRecue]) -> [NotificationRecue] {
        liste.map { recue in
            var recue = recue
            recue.etiquettes = parId[recue.id]
            return recue
        }
    }

    private struct Champs: Decodable, Sendable {
        let id: Int?
        let etiquettes: [NotificationRecue.Etiquette]?
    }
}
