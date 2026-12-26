// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Qui a la main sur un dossier (coprofirst#4056, #819) : servi au-dessus du plancher, jamais
// composé. Lu dans le corps de GET /tickets (`AuDessusDeLaListe`) et dans `meta.affaire` de GET /flux.

private func main(
    _ mot: String?, _ prestataires: String? = "", statut: String = "en_cours", suivi: String? = nil,
    fusionnee: Bool = false
) -> QuiALaMain? {
    QuiALaMain(mot: mot, prestataires: prestataires, statut: statut, suivi: suivi, fusionnee: fusionnee)
}

/// Non servi : rien, la carte garde sa pastille d'état. Vide : servi, et chez personne.
@Test func nonServiNEstPasChezPersonne() {
    #expect(main(nil) == nil)
    let personne = main("", statut: "publie")
    #expect(personne != nil)
    #expect(personne?.capsule == nil)
    #expect(personne?.noms == nil)
    #expect(personne?.enClair == [])
}

@Test func leMotServiEtLaTeinteDeLEtat() {
    #expect(main("Syndic")?.capsule == "Syndic")
    #expect(main("Syndic")?.teinte == "en_cours")
    #expect(main("Résolu", statut: "publie", suivi: "résolu")?.teinte == "résolu", "le suivi d'une actualité")
}

@Test func chezLePrestataireOnLeNomme() {
    let lue = main("Prestataire", "Otis, Schindler", statut: "chez_prestataire")
    #expect(lue?.noms == "Otis, Schindler")
    #expect(lue?.enClair == ["État : Prestataire", "Prestataire : Otis, Schindler"])
}

/// Absorbé : l'état reçu est celui de sa principale.
@Test func unDossierAbsorbeSeDitFusionne() {
    let lue = main("Prestataire", "Otis", statut: "chez_prestataire", fusionnee: true)
    #expect(lue?.capsule == "Fusionné")
    #expect(lue?.teinte == "")
    #expect(lue?.noms == nil)
}

/// La liste : le dossier 41 de l'API simulée, lu comme le service réel le lit ; un champ
/// illisible n'éteint que lui ; une installation antérieure ne sert rien.
@Test func laMainSeRelitDansLeCorpsServi() async throws {
    let lues = try await client(servant: FixturesDetailAffaire.affaires).getTickets().ok.body.json
    let ticket = try #require(lues.first { $0.id == 41 })
    let servi = AuDessusDeLaListe(corps: Data(FixturesDetailAffaire.affaires.utf8))
    #expect(servi.quiALaMain(ticket)?.capsule == "Syndic")
    #expect(AuDessusDeLaListe(corps: nil).quiALaMain(ticket) == nil)
    let casse = AuDessusDeLaListe(corps: Data(#"[{"id": 41, "a_la_main": 7, "nombre_suites": 2}]"#.utf8))
    #expect(casse.quiALaMain(ticket) == nil)
    #expect(casse.nombre(41) == 2)
}

@Test func laMainSeLitAuFil() throws {
    let meta = try #require(
        MetaDuFil(
            json: #"""
                {"affaire": {"statut": "chez_prestataire", "a_la_main": "Prestataire",
                 "prestataires_en_main": "Otis"}}
                """#))
    var element = Apercu.fil[0]
    element.poser(meta)
    #expect(element.quiALaMain?.noms == "Otis")
    element.poser(MetaDuFil(json: #"{"affaire": {"statut": "en_cours"}}"#))
    #expect(element.quiALaMain == nil, "installation antérieure")
}
