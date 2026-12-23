// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Le conseil enregistre le locataire qui emménage (#723, coprofirst#3778, contrat 3.19.0) : les
// routes `/bailleur/arrivants*` ne s'ouvrent qu'au-dessus du plancher ; les requêtes partent telles
// que le contrat les veut (champs vides absents, `null` EXPLICITE pour effacer) ; l'API simulée tient
// le remplacement d'un bail en cours comme le serveur.

private func residence(_ contrat: VersionContrat = .arrivants) -> Installation {
    Installation(
        adresse: URL(string: "https://arrivants.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func objet(_ corps: Data?) throws -> [String: Any] {
    let donnees = try #require(corps)
    return try #require(try JSONSerialization.jsonObject(with: donnees) as? [String: Any])
}

@Suite struct ArrivantsPorteTests {
    @Test func laPorteSeFermeAuPlancher() {
        #expect(residence().sert(.arrivants))
        #expect(!residence(.personneExterieure).sert(.arrivants), "3.18.0 : pas encore les routes")
    }
}

@Suite struct ArrivantsSaisieTests {
    @Test func ilFautUnLotEtUnNom() {
        var saisie = SaisieArrivant()
        #expect(saisie.incomplete)
        saisie.lotIds = [31]
        #expect(saisie.incomplete, "sans nom")
        saisie.nom = "  "
        #expect(saisie.incomplete, "un nom blanc ne compte pas")
        saisie.nom = "EXEMPLE"
        #expect(!saisie.incomplete)
    }

    @Test func lesChampsVidesPartentNil() {
        var saisie = SaisieArrivant()
        saisie.lotIds = [32, 31]
        saisie.nom = "EXEMPLE"
        saisie.courriel = " "
        let envoye = saisie.envoye
        #expect(envoye.lotIds == [31, 32])
        #expect(envoye.prenom == nil && envoye.courriel == nil && envoye.telephone == nil)
        #expect(envoye.sortiePrevue == nil)
        saisie.avecSortiePrevue = true
        #expect(saisie.envoye.sortiePrevue != nil)
    }

    @Test func uneCorrectionParCompteNeTouchePasLesCoordonnees() throws {
        let bail = try FixturesArrivants.sansBailleurLus()[0]
        var correction = CorrectionBail(bail)
        #expect(!correction.parUnCompte)
        #expect(!correction.incomplete)
        correction.nom = ""
        #expect(correction.incomplete)
        correction.parUnCompte = true
        #expect(!correction.incomplete)
        #expect(correction.envoyee.coordonnees == nil)
    }
}

@Suite struct ArrivantsRequetesTests {
    @Test func enregistrerEnvoieLeCorpsDuContrat() async throws {
        let route = "POST /bailleur/arrivants"
        let serveur = ServeurParMethode([route: (.created, "[]")])
        var saisie = SaisieArrivant()
        saisie.lotIds = [31]
        saisie.nom = "EXEMPLE"
        saisie.prenom = "Sacha"
        _ = try await ServiceAPI(transport: { _ in serveur }).enregistrer(saisie, dans: residence())
        let lu = try objet(serveur.corps(de: route))
        #expect(lu["lot_ids"] as? [Int] == [31])
        #expect(lu["locataire_nom"] as? String == "EXEMPLE")
        #expect(lu["locataire_prenom"] as? String == "Sacha")
        #expect(lu["locataire_email"] == nil || lu["locataire_email"] is NSNull, "vide : rien")
        #expect(lu["date_entree"] as? String == FormatsDuSite.jourISO(saisie.entree))
    }

    @Test func corrigerEffaceParUnNullExplicite() async throws {
        let route = "PATCH /bailleur/arrivants/5"
        let serveur = ServeurParMethode([route: (.ok, try FixturesArrivants.sansBailleur.dropFirstLastObject())])
        let bail = try FixturesArrivants.sansBailleurLus()[0]
        var correction = CorrectionBail(bail)
        correction.telephone = ""
        correction.avecSortiePrevue = false
        try await ServiceAPI(transport: { _ in serveur }).corriger(bail: 5, correction.envoyee, dans: residence())
        let lu = try objet(serveur.corps(de: route))
        #expect(lu["locataire_telephone"] is NSNull, "vidé : le serveur ne lit que les champs ENVOYÉS")
        #expect(lu["date_sortie_prevue"] is NSNull)
        #expect(lu["locataire_nom"] as? String == "du lot 450")
    }

    @Test func terminerEnvoieLaDateOuRien() async throws {
        let route = "POST /bailleur/arrivants/5/terminer"
        let serveur = ServeurParMethode([route: (.ok, try FixturesArrivants.sansBailleur.dropFirstLastObject())])
        try await ServiceAPI(transport: { _ in serveur }).terminer(bail: 5, le: "2026-12-20", dans: residence())
        #expect(try objet(serveur.corps(de: route))["date_sortie_reelle"] as? String == "2026-12-20")
    }

    @Test func unRefusSeDitAvecLaPhraseDuServeur() async throws {
        let phrase = "Le lot n'appartient pas à cette résidence"
        let serveur = ServeurParMethode([
            "POST /bailleur/arrivants": (.unprocessableContent, #"{"detail": "\#(phrase)"}"#)
        ])
        var saisie = SaisieArrivant()
        saisie.lotIds = [31]
        saisie.nom = "EXEMPLE"
        do {
            _ = try await ServiceAPI(transport: { _ in serveur }).enregistrer(saisie, dans: residence())
            Issue.record("le refus doit remonter")
        } catch {
            #expect(ErreurService.depuis(error).phrase == phrase)
        }
    }
}

@Suite struct ArrivantsSimulesTests {
    @Test func leBailSansBailleurSeLitAuConseilSeulement() throws {
        let baux = BauxSimules()
        #expect(try baux.conseil().contains { $0.id == 5 })
        #expect(try !baux.plancher().contains { $0.id == 5 }, "le plancher ne sert jamais un bail sans bailleur")
    }

    @Test func unArrivantRemplaceLeBailEnCoursDuLot() throws {
        let baux = BauxSimules()
        var saisie = SaisieArrivant()
        saisie.lotIds = [450]
        saisie.nom = "EXEMPLE"
        let crees = try baux.enregistrer(saisie.envoye)
        #expect(crees.count == 1)
        let tous = try baux.conseil()
        let ancien = try #require(tous.first { $0.id == 5 })
        #expect(ancien.termine, "le bail en cours du lot est terminé")
        #expect(ancien.dateSortieReelle == saisie.envoye.entree)
        #expect(tous.contains { $0.id == crees[0].id && $0.enCours })
    }

    @Test func corrigerPuisTerminer() throws {
        let baux = BauxSimules()
        let depart = try #require(try baux.conseil().first { $0.id == 5 })
        var correction = CorrectionBail(depart)
        correction.nom = "AUTRE"
        try baux.corriger(bail: 5, correction.envoyee)
        #expect(try baux.conseil().first { $0.id == 5 }?.locataireNom == "AUTRE")
        try baux.terminer(bail: 5, le: "2026-12-20")
        let tous = try baux.conseil()
        let fini = try #require(tous.first { $0.id == 5 })
        #expect(fini.termine && fini.dateSortieReelle == "2026-12-20")
    }

    @Test func unBailInconnuSeDitIntrouvable() {
        #expect(throws: ErreurService.self) { try BauxSimules().terminer(bail: 999, le: nil) }
    }
}

extension String {
    /// Le premier objet d'un tableau JSON servi (`[{…}]` → `{…}`) : la réponse d'une route qui rend UN bail.
    func dropFirstLastObject() throws -> String {
        let lu = try JSONSerialization.jsonObject(with: Data(utf8))
        let tableau = try #require(lu as? [Any])
        let premier = try #require(tableau.first)
        let objet = try JSONSerialization.data(withJSONObject: premier)
        return try #require(String(bytes: objet, encoding: .utf8))
    }
}
