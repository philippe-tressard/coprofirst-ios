// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

// Le logement dans la barre du Fil : jamais coupé en son milieu. « Bât. 4 (… » (vu sur un iPhone le
// 26/12/2026) devient « Bât. 4 », entier. Les formes sont celles du serveur (`utils/logement.py`).

private let tailles: [DynamicTypeSize] = [
    .xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
]

@Test(arguments: [
    ("Bât. 4 (A), T4 duplex, 12ème étage", "Bât. 4"), ("Bât. A, T3, 2ème étage", "Bât. A"),
    ("Bât. C — sans lot — 2ème", "Bât. C"), ("Block 4 (A), T4, 12th floor", "Block 4"),
], tailles)
@MainActor
func unLogementTropLongSeDitParSaFormeCourte(cas: (String, String), taille: DynamicTypeSize) {
    let ecrit = PastilleLogement.dansLaBarre(cas.0, taille: taille)
    #expect(ecrit == cas.1)
    #expect(
        PastilleLogement.largeurEntiere(ecrit, taille: taille) <= PastilleLogement.largeurTexte, "tient en entier")
}

@Test @MainActor func unLogementCourtSeDitEnEntier() {
    #expect(PastilleLogement.dansLaBarre("Bât. A", taille: .large) == "Bât. A")
    #expect(PastilleLogement.dansLaBarre("Bât. D, T3", taille: .xSmall) == "Bât. D, T3", "il tient")
}
