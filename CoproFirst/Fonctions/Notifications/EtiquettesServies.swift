// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les pastilles de la cloche, servies au-dessus du plancher (`etiquettes` de `NotificationRead`,
/// contrat 4.17.0, coprofirst#4053, #809), relues dans le corps servi (`CorpsServi.garder`).
struct EtiquettesServies: Sendable {
    private let parId: [Int: [NotificationRecue.Etiquette]]

    /// Le corps de GET /notifications ; illisible ou d'une installation antérieure : aucune pastille.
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
