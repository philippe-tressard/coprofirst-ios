// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

/// Une pastille reste une capsule sur une ligne ; sur deux, son arrondi est borné et le texte reste dedans (#775).
@MainActor @Suite struct FormeDePastilleTests {
    @Test func lArrondiEstBorne() {
        #expect(FormeDePastille.rayon(hauteur: 44, borne: 22) == 22, "une ligne : la demi-hauteur")
        #expect(FormeDePastille.rayon(hauteur: 58, borne: 33) == 29, "une ligne au très grand texte")
        #expect(FormeDePastille.rayon(hauteur: 116, borne: 33) == 33, "deux lignes : la borne")
    }
}
