// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le journal du chemin d'une demande d'ouverture du Fil, en Debug (#350).

@MainActor
@Test func laDemandePoseeEtEffaceeSeNoteAuJournal() {
    let reglages = UserDefaults(suiteName: "fr.coprofirst.tests.journal-fil.\(UUID().uuidString)") ?? .standard
    let parcours = Parcours(
        service: ServiceSimule(delai: .zero),
        connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    parcours.aOuvrir = "sondage_ouvert:3"
    #expect(JournalDuFil.commun.lignes.last == "demande posée : sondage_ouvert:3")
    parcours.aOuvrir = nil
    #expect(JournalDuFil.commun.lignes.last == "demande effacée")
}

@MainActor
@Test func leJournalGardeSesDernieresLignesAuPlafond() {
    let journal = JournalDuFil()
    for rang in 0..<(JournalDuFil.plafond + 5) { journal.noter("ligne \(rang)") }
    #expect(journal.lignes.count == JournalDuFil.plafond)
    #expect(journal.lignes.last == "ligne \(JournalDuFil.plafond + 4)")
    #expect(journal.nouveauFil() != journal.nouveauFil())
}
