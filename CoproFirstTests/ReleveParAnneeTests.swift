// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les relevés de l'onglet Consommations, rangés par année (#524).

private func releve(_ id: Int, le jour: String) -> Releve {
    Releve(id: id, dateReleve: jour, index: nil, note: nil, photoUrl: nil)
}

struct ReleveParAnneeTests {
    /// Un relevé du 1er janvier se range dans l'année que sa date affichée dit, à Paris comme le
    /// serveur (`horloge.aujourd_hui`) et le site (`anneeDe`, coprofirst#3059), quel que soit le
    /// fuseau de l'appareil. `date_releve` est un JOUR, lu à minuit UTC : au fuseau de
    /// l'appareil, à New York, c'était encore le 31 décembre, l'année d'avant. Rouge sur l'ancien
    /// code sous `TEST_RUNNER_TZ=America/New_York` seulement : en UTC (la CI) et à Paris il passait
    /// aussi ; la récidive est tenue partout par la règle « fuseau » de `verifier-ecritures-vues.py`.
    @Test func leReleveDuPremierJanvierVaDansSonAnnee() {
        let groupes = Releve.parAnnee([
            releve(3, le: "2026-01-01"), releve(2, le: "2025-12-31"), releve(1, le: "2025-01-01"),
        ])
        #expect(groupes.map(\.annee) == [2026, 2025])
        #expect(groupes.map { $0.releves.map(\.id) } == [[3], [2, 1]])
        #expect(FormatsDuSite.date("2026-01-01").hasSuffix("2026"), "la date affichée dit la même année")
    }

    @Test func uneDateIllisibleSeRangeALaFin() {
        let groupes = Releve.parAnnee([releve(2, le: ""), releve(1, le: "2024-06-01")])
        #expect(groupes.map(\.annee) == [2024, nil])
    }
}
