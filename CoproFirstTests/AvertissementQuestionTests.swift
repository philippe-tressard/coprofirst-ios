// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Testing

@testable import CoproFirst

/// La phrase sous le champ de la question (#830) : servie dans la langue du compte, affichée telle quelle.
@Suite struct AvertissementQuestionTests {
    private func etat(_ suite: String) -> String {
        #"{"disponible": true, "texte_disponible": true\#(suite)}"#
    }

    @Test(arguments: ["Une phrase servie en français.", "A sentence served in English."])
    func laPhraseServieSAfficheTelleQuelle(_ phrase: String) throws {
        let lu = try FixturesReglement.etatLu(etat(#", "avertissement_question": "\#(phrase)""#))
        #expect(lu.avertissementQuestion == phrase)
    }

    @Test(arguments: [
        "", #", "avertissement_question": null"#, #", "avertissement_question": """#,
        #", "avertissement_question": ["illisible"]"#,
    ])
    func sansPhraseLisibleRienNeSAfficheEtLeResteSeLit(_ suite: String) throws {
        let lu = try FixturesReglement.etatLu(etat(suite))
        #expect(lu.avertissementQuestion == nil)
        #expect(lu.disponible && lu.texteDisponible)
    }
}
