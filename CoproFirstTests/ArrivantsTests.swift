// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Le conseil enregistre le locataire qui emménage (#723, coprofirst#3778) : les requêtes des routes
// `/bailleur/arrivants*` partent telles que le contrat les veut (champs vides absents, `null` EXPLICITE
// pour effacer) ; l'API simulée tient le remplacement d'un bail en cours comme le serveur.

private func residence(_ contrat: VersionContrat = .plancher) -> Installation {
    Installation(
        adresse: URL(string: "https://arrivants.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func objet(_ corps: Data?) throws -> [String: Any] {
    let donnees = try #require(corps)
    return try #require(try JSONSerialization.jsonObject(with: donnees) as? [String: Any])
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
        _ = try await ServiceAPI(transport: { _ in serveur }).terminer(bail: 5, le: "2026-12-20", dans: residence())
        #expect(try objet(serveur.corps(de: route))["date_sortie_reelle"] as? String == "2026-12-20")
    }

    @Test(arguments: [
        (LecteurDuBail.conseil, "POST /bailleur/arrivants/5/annuler-sortie"),
        (.bailleur, "POST /bailleur/baux/5/annuler-sortie"),
    ])
    func annulerPrendLaRouteDeQuiRegardeEtDitLeRefus(_ lecteur: LecteurDuBail, _ route: String) async throws {
        let phrase = "Un autre locataire est déjà attendu sur ce lot"
        let serveur = ServeurParMethode([route: (.conflict, #"{"detail": "\#(phrase)"}"#)])
        do {
            try await ServiceAPI(transport: { _ in serveur })
                .annulerSortie(bail: 5, vuPar: lecteur, dans: residence())
            Issue.record("le refus doit remonter")
        } catch {
            #expect(ErreurService.depuis(error).phrase == phrase)
        }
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
    /// Le jour du faux serveur, donné par qui appelle (#942) : un essai ne lit pas celui du poste.
    private let jour = "2026-12-15"

    @Test func leBailSansBailleurSeLitAuConseilSeulement() throws {
        let baux = BauxSimules()
        #expect(try baux.conseil().contains { $0.id == 5 })
        #expect(try !baux.bailleur().contains { $0.id == 5 }, "le bailleur ne lit jamais un bail sans bailleur")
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
        try baux.terminer(bail: 5, le: "2026-12-20", aujourdhui: jour)
        let tous = try baux.conseil()
        let fini = try #require(tous.first { $0.id == 5 })
        #expect(fini.termine && fini.dateSortieReelle == "2026-12-20")
    }

    @Test func uneSortieAVenirGardeLeBailPuisSAnnule() throws {
        let baux = BauxSimules()
        let rendu = try baux.terminer(bail: 5, le: "2099-01-31", gardeAVenir: true, aujourdhui: jour)
        #expect(rendu.enCours && rendu.sortieAVenir())
        #expect(!rendu.sortieAVenir(apres: "2099-01-31"), "le jour même, elle ne s'annule plus")
        try baux.annulerSortie(bail: 5, aujourdhui: jour)
        let repris = try #require(try baux.conseil().first { $0.id == 5 })
        #expect(repris.statut == "actif" && repris.dateSortieReelle == nil)
        #expect(throws: ErreurService.self) { try baux.annulerSortie(bail: 5, aujourdhui: jour) }
    }

    /// Une sortie « à venir » se juge au jour du faux serveur, pas à celui du poste (#942) : le jour
    /// venu à SON horloge, elle termine le bail, et celle qui attendait ne s'annule plus.
    @Test func uneSortieSeJugeAuJourDuFauxServeur() throws {
        let passee = try BauxSimules().terminer(bail: 5, le: "2098-06-30", gardeAVenir: true, aujourdhui: "2099-01-01")
        #expect(passee.termine, "le 30/06/2098 est passé au 01/01/2099")
        let baux = BauxSimules()
        let attendue = try baux.terminer(bail: 5, le: "2099-01-31", gardeAVenir: true, aujourdhui: jour)
        #expect(attendue.enCours)
        #expect(throws: ErreurService.self) { try baux.annulerSortie(bail: 5, aujourdhui: "2099-02-01") }
        #expect(try baux.terminer(bail: 5, le: nil, aujourdhui: "2099-03-01").dateSortieReelle == "2099-03-01")
    }

    @Test func dUneResidenceAnterieureUneDateAVenirTermine() throws {
        let rendu = try BauxSimules().terminer(bail: 5, le: "2099-01-31", aujourdhui: jour)
        #expect(rendu.termine && !rendu.sortieAVenir())
    }

    @Test func lOccupantEstCeluiDontLaSortieEstEnregistree() throws {
        let occupant = try #require(try BauxSimules().conseil().first { $0.id == 5 })
        var partant = occupant
        partant.dateSortieReelle = "2099-01-31"
        #expect([occupant, partant].enPlace(lot: 450)?.dateSortieReelle == "2099-01-31")
        #expect([occupant].enPlace(lot: 450) == occupant)
        #expect([occupant].enPlace(lot: 1) == nil)
    }

    @Test func unBailInconnuSeDitIntrouvable() {
        #expect(throws: ErreurService.self) { try BauxSimules().terminer(bail: 999, le: nil, aujourdhui: jour) }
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
