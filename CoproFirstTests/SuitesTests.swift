// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le nombre de suites d'un dossier sur sa carte repliée (coprofirst#3853) : servi pour CE
// lecteur, au-dessus du plancher, jamais recompté. Lu dans le corps de GET /tickets
// (`AuDessusDeLaListe`) et dans `meta.affaire` de GET /flux (`MetaDuFil`).

// MARK: - Dossiers : le corps de GET /tickets

/// La réponse simulée de l'API, jugée contre le contrat (`FixturesDetailAffaire`) : le dossier 41
/// le sert, les autres non — 0, sans pastille.
@Test func lesSuitesSeRelisentDansLeCorpsServi() {
    let suites = AuDessusDeLaListe(corps: Data(FixturesDetailAffaire.affaires.utf8))
    #expect(suites.nombre(41) == 3)
    #expect(suites.nombre(31) == 0, "non servi : aucune")
    #expect(suites.nombre(999) == 0, "un dossier absent de la liste")
}

/// Un `null`, une valeur illisible : rien pour CE dossier, et le compte des autres tient.
@Test func unCompteIllisibleNEteintQueLuiMeme() {
    let corps = #"""
        [{"id": 1, "nombre_suites": 2}, {"id": 2, "nombre_suites": null},
         {"id": 3, "nombre_suites": "trois"}, {"id": 4, "nombre_suites": 0}, {"nombre_suites": 5}]
        """#
    let suites = AuDessusDeLaListe(corps: Data(corps.utf8))
    #expect(suites.nombre(1) == 2)
    #expect(suites.nombre(2) == 0)
    #expect(suites.nombre(3) == 0)
    #expect(suites.nombre(4) == 0)
}

/// Une installation antérieure, un corps non gardé ou illisible : aucun compte (défaut fermé).
@Test func sansCorpsLisibleAucuneSuite() {
    #expect(AuDessusDeLaListe(corps: nil).nombre(41) == 0)
    #expect(AuDessusDeLaListe(corps: Data("pas du JSON".utf8)).nombre(41) == 0)
    #expect(AuDessusDeLaListe(corps: Data(#"{"detail": "x"}"#.utf8)).nombre(41) == 0)
}

// MARK: - Fil : `meta.affaire`

/// Servi, il se pose sur l'élément ; absent, 0 ; illisible, il n'emporte ni l'échéance ni les
/// natures (`Tolere`).
@Test func leFilLitLeNombreServiDansMetaAffaire() throws {
    func element(_ meta: String) -> ElementDuFil {
        var element = ElementDuFil(
            id: "ticket_ouvert:1", type: "ticket_ouvert", date: .now, titre: "Dossier", detail: nil, badges: [],
            meConcerne: false, cible: .affaire(id: 1), echeance: EcheanceDuFil(metaJSON: meta))
        element.poser(MetaDuFil(json: meta))
        return element
    }
    #expect(element(#"{"affaire": {"natures": ["activite"], "nombre_suites": 4}}"#).suites == 4)
    #expect(element(#"{"affaire": {"natures": ["activite"]}}"#).suites == 0)
    #expect(element(#"{"affaire": {"natures": ["activite"], "nombre_suites": null}}"#).suites == 0)
    let illisible = element(#"""
        {"affaire": {"debut": "2026-12-03T09:00:00Z", "echeance": {"etat": "a_venir", "libelle": "J-2"},
         "natures": ["calendrier"], "nombre_suites": "beaucoup"}}
        """#)
    #expect(illisible.suites == 0)
    #expect(illisible.natures == ["calendrier"], "les natures tiennent")
    #expect(illisible.echeance?.libelle == "J-2", "l'échéance tient")
}

/// Le dossier 41 dit le même compte au Fil et dans la liste simulés : un seul serveur.
@Test func leFilEtLaListeSimulesDisentLeMemeCompte() throws {
    let fil = Apercu.filInvente(.appareil)
    let liste = Apercu.affaires
    for id in [41, 38] {
        let auFil = try #require(fil.first { $0.cible == .affaire(id: id) })
        let enListe = try #require(liste.first { $0.id == id })
        #expect(auFil.suites == enListe.suites, "dossier \(id)")
        #expect(auFil.suites > 0)
    }
}

// MARK: - La pastille

/// Rien sans au moins une suite ; « suite » accordé au nombre ; l'anglais du site
/// (`front/tables-clients.json` 1.42.0).
@Test func laPastilleSAccordeEtSeTaitAZero() {
    #expect(!TextesSuites.aMontrer(0))
    #expect(!TextesSuites.aMontrer(-1))
    #expect(TextesSuites.aMontrer(1))
    #expect(TextesSuites.mot(1) == "suite")
    #expect(TextesSuites.mot(2) == "suites")
    #expect(TextesSuites.enClair(1) == "1 suite")
    #expect(TextesSuites.enClair(1234) == "1\u{202F}234 suites", "le format nombre du site")
    #expect(Langue.texte("suite", dans: .en) == "follow-up")
    #expect(Langue.texte("suites", dans: .en) == "follow-ups")
    #expect(Langue.texte("Suites du dossier", dans: .en) == "Follow-ups on this case")
}

/// La teinte de la pastille sur la carte d'un dossier : `--nature-fort` du site, par sa nature
/// (`natureDe` : l'actualité prime, puis la date), le primaire sans nature.
@Test func laTeinteSuitLaNatureDuDossier() throws {
    #expect(NatureAffaire.de([])?.teinte == nil)
    #expect(try #require(NatureAffaire.de(["activite"])).teinte == \Palette.orange)
    #expect(try #require(NatureAffaire.de(["calendrier", "actualite"])).teinte == \Palette.info)
    #expect(try #require(NatureAffaire.de(["calendrier"])).teinte == \Palette.violet)
}
