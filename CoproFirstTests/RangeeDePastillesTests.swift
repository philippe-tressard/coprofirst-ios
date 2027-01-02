// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

/// Le fondu d'une rangée de pastilles (#888) : au bord où il en reste, et là seulement.
struct RangeeDePastillesTests {
    private func restes(_ decalage: CGFloat, contenu: CGFloat) -> (Bool, Bool) {
        let lus = RestesDeRangee(decalage: decalage, largeur: 300, contenu: contenu)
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

    /// #912 : plus large que la rangée, la pastille passe à la ligne dans la place qui se voit ; sinon rien ne change.
    @Test func unePastilleTientDansSaRangee() {
        let texte: (ProposedViewSize) -> CGSize = { propose in
            propose.width.map { CGSize(width: min($0, 496), height: $0 < 496 ? 116 : 58) }
                ?? CGSize(width: 496, height: 58)
        }
        #expect(PlafondDePastille.largeur(place: 370, retrait: 12) == 346)
        #expect(PlafondDePastille.taille(texte, largeur: 346) == CGSize(width: 346, height: 116))
        #expect(PlafondDePastille.taille(texte, largeur: 800) == CGSize(width: 496, height: 58))
        #expect(PlafondDePastille.taille(texte, largeur: nil) == CGSize(width: 496, height: 58))
    }

    /// Avec une marge de 16 en retrait du contenu, le repos est à -16 et le bout à 216.
    @Test func laMargeEnRetraitNEstPasUnReste() {
        #expect(restes(-16, contenu: 268) == (false, false))
        #expect(restes(-16, contenu: 500) == (false, true))
        #expect(restes(216, contenu: 500) == (true, false))
    }
}
