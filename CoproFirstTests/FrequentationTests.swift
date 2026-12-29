// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Testing

@testable import CoproFirst

// Les utilisateurs d'une page sur une longue portée sont un cumul (coprofirst#4263, #869).

struct FrequentationTests {
    @Test func seulesLAnneeEtLeTotalSeDisentCumules() {
        #expect(PorteeTelemetrie.allCases.filter(TextesTelemetrie.cumule) == [.annee, .total])
        #expect(TextesTelemetrie.vuesEtCumules(58, 21).hasSuffix("Utilisateurs cumulés : 21"))
    }

    /// Sans record servi pour le mois, aucun n'est inventé.
    @Test func sansRecordDuMoisAucunNeParait() {
        let libelles = TextesTelemetrie.indicateurs(.init(vues: 12), .total).map(\.libelle)
        #expect(!libelles.contains { $0.hasPrefix("Record mois") })
    }

    /// Un mois sans nombre d'utilisateurs : ses vues seules, rien d'inventé.
    @Test func unBatonSansUtilisateursDitSesVuesSeules() {
        let baton = TableauTelemetrie.Baton(label: "2026-03", total: 12, uniques: nil)
        #expect(TextesTelemetrie.valeur(baton) == "12 vues")
    }
}
