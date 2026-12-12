// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// L'app en anglais (#540) : le catalogue est EMBARQUÉ, et les tests jouent en français, forcé
// par le schéma (`language: fr`, project-schemas.yml) — sur un simulateur réglé en anglais,
// comme ceux de la CI, `deLAppareil` dirait sinon « en » et chaque texte attendu en français
// rougirait. Aucun test ne pose la langue appliquée (`Langue.appliquer`) : elle est commune à
// tous, et les tests jouent en parallèle. L'anglais se lit par `Langue.texte(_:dans:)`.

@Test func lAppEmbarqueLeFrancaisPuisLAnglais() {
    #expect(Langue.embarquees == [.fr, .en])
}

@Test func lesTestsJouentEnFrancaisQuelQueSoitLeSimulateur() {
    #expect(Langue.deLAppareil == .fr, "le schéma de test force le français (language: fr)")
    #expect(Langue.courante == .fr)
    #expect(Langue.texte("Profil") == "Profil")
}

@Test func leChoixDuCompteLEmporteSurLAppareil() {
    #expect(Langue.effective(choix: "en") == .en)
    #expect(Langue.effective(choix: "fr") == .fr)
    #expect(Langue.effective(choix: nil) == Langue.deLAppareil, "aucun choix : l'appareil")
    #expect(Langue.effective(choix: "") == Langue.deLAppareil, "« » : l'appareil (choix_a_enregistrer)")
    #expect(Langue.effective(choix: "de") == Langue.deLAppareil, "une langue non embarquée : l'appareil")
}

@Test func leCatalogueEmbarqueSeLitEnAnglais() {
    #expect(Langue.texte("Profil", dans: .en) == "Profile")
    #expect(Langue.texte("Mes lots & accès", dans: .en) == "My units & access", "lot se dit unit (glossaire)")
    #expect(Langue.texte("0 vote", dans: .en) == "0 votes", "0 prend le pluriel en anglais")
    #expect(Langue.texte("0 vote", dans: .fr) == "0 vote")
    let jamaisTraduite = "Une phrase que le catalogue ne connaît pas"  // langue : une clé absente, exprès
    #expect(Langue.texte(LocalizedStringResource(stringLiteral: jamaisTraduite), dans: .en) == jamaisTraduite,
            "une clé absente se lit en français, jamais en clé brute vide")
}

/// Un mot français, deux notions (#559) : le titre d'une affaire, d'une idée, d'une annonce ou d'un
/// sondage reste « Title » ; celui d'une affiche de hall, un titre de rubrique, se dit « Heading » comme
/// au site. Deux clés, et le français de la seconde reste « Titre » — jamais sa clé brute.
@Test func unTitreDeRubriqueSeDitHeadingSansChangerLeFrancais() {
    #expect(Langue.texte(TextesAnnoncesHall.titreDeRubrique, dans: .en) == "Heading")
    #expect(Langue.texte(TextesAnnoncesHall.titreDeRubrique, dans: .fr) == "Titre")
    #expect(Langue.texte("Titre", dans: .en) == "Title")
    #expect(Langue.texte("Titre", dans: .fr) == "Titre")
}
