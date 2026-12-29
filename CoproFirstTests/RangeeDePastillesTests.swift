// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Testing

@testable import CoproFirst

/// Le fondu d'une rangée de pastilles (#888) : au bord où il en reste, et là seulement.
struct RangeeDePastillesTests {
    private func restes(_ decalage: CGFloat, contenu: CGFloat, debord: CGFloat = 0) -> (Bool, Bool) {
        let lus = RestesDeRangee(decalage: decalage, largeur: 300, contenu: contenu, debord: debord)
        return (lus.avant, lus.apres)
    }

    @Test func rienQuandToutTient() {
        #expect(restes(0, contenu: 300) == (false, false))
        #expect(restes(0, contenu: 200) == (false, false))
    }

    @Test func leBordOuIlEnReste() {
        #expect(restes(0, contenu: 500) == (false, true))
        #expect(restes(100, contenu: 500) == (true, true))
        #expect(restes(200, contenu: 500) == (true, false))
    }

    @Test func ceQuiSeDessineAuDelaDuCadreNEstPasCache() {
        #expect(restes(0, contenu: 310, debord: 16) == (false, false))
        #expect(restes(16, contenu: 500, debord: 16) == (false, true))
        #expect(restes(184, contenu: 500, debord: 16) == (true, false))
    }
}
