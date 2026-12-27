// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Un badge du lot confié à une personne extérieure (#720, coprofirst#3777, contrat 3.18.0) : la
// personne et le geste se relisent dans le corps servi, au-dessus du plancher ; le geste ne
// s'offre que sur `peut_confier` servi ; le PUT et le DELETE
// partent tels que le contrat les veut, et un refus se dit avec la phrase du serveur.

private let residence = Installation(
    adresse: URL(string: "https://badges.test")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

/// `GET /acces/mes-vigiks` tel que le sert coprofirst v4.7.0 : un badge en main d'une personne
/// extérieure, un autre que le compte peut confier.
private let vigiksServis = #"""
    [{"id": 11, "code": "A1", "statut": "actif", "chez_locataire": false, "lot_id": 15, "perimetre_cible": [],
      "perimetre_libelle": "", "cree_le": "2025-01-10T09:00:00Z", "personne_exterieure": null,
      "peut_confier": true},
     {"id": 12, "code": "A2", "statut": "actif", "chez_locataire": false, "lot_id": 15, "perimetre_cible": [],
      "perimetre_libelle": "", "cree_le": "2025-01-10T09:00:00Z", "peut_confier": false,
      "personne_exterieure": {"id": 4, "fonction": "Infirmière", "nom": "Camille EXEMPLE",
       "telephone": "01 99 00 00 12", "courriel": null}}]
    """#

/// La même liste au plancher (contrat 3.16.0) : ni personne, ni geste.
private let vigiksAuPlancher = #"""
    [{"id": 11, "code": "A1", "statut": "actif", "chez_locataire": false, "lot_id": 15, "perimetre_cible": [],
      "perimetre_libelle": "", "cree_le": "2025-01-10T09:00:00Z"}]
    """#

/// Un badge confié, sa fiche servie avec ou sans le champ `masquee` (`suite`).
private func vigikConfie(_ fonction: String, _ nom: String, _ suite: String) -> String {
    #"""
    [{"id": 11, "code": "A1", "statut": "actif", "chez_locataire": false, "lot_id": 15, "perimetre_cible": [],
      "perimetre_libelle": "", "cree_le": "2025-01-10T09:00:00Z", "peut_confier": true,
      "personne_exterieure": {"id": 4, "fonction": "\#(fonction)", "nom": "\#(nom)"\#(suite)}}]
    """#
}

private func mesVigiks(_ corps: String) async throws -> [AccesDetenu] {
    try await ServiceAPI(transport: { _ in TransportFixe(corps: corps) }).mesAcces(.vigik, dans: residence)
}

private func badge(_ id: Int = 11, statut: String = "actif", chezLocataire: Bool = false, peutConfier: Bool = true)
    -> AccesDetenu {
    AccesDetenu(
        id: id, code: "A\(id)", statut: statut, type: "vigik", chezLocataire: chezLocataire,
        peutConfier: peutConfier)
}

@Suite struct PersonneExterieureLueTests {
    @Test func laPersonneEtLeGesteSeRelisentDansLeCorpsServi() async throws {
        let lus = try await mesVigiks(vigiksServis)
        #expect(lus.map(\.id) == [11, 12])
        #expect(lus[0].personneExterieure == nil)
        #expect(lus[0].peutConfier)
        let personne = try #require(lus[1].personneExterieure)
        #expect(personne.fonction == "Infirmière")
        #expect(personne.nom == "Camille EXEMPLE")
        #expect(personne.telephone == "01 99 00 00 12")
        #expect(personne.courriel == nil)
        #expect(!lus[1].peutConfier, "absent ou faux : aucun geste")
    }

    @Test func auPlancherNiPersonneNiGeste() async throws {
        let lus = try await mesVigiks(vigiksAuPlancher)
        #expect(lus.count == 1)
        #expect(lus[0].personneExterieure == nil)
        #expect(!lus[0].peutConfier)
    }

    /// La fiche d'avant une vente (`masquee`, contrat 4.29.0) : le libellé servi, en français ou en
    /// anglais, passe tel quel ; on ne la corrige pas et la saisie s'ouvre vierge (#850).
    @Test(arguments: [
        ("Confié avant la vente", "nom connu du conseil syndical"),
        ("Handed over before the sale", "name known to the co-ownership board"),
    ])
    func uneFicheMasqueeSeConfieSurUneSaisieVierge(fonction: String, nom: String) async throws {
        let lu = try #require(try await mesVigiks(vigikConfie(fonction, nom, #", "masquee": true"#)).first)
        let personne = try #require(lu.personneExterieure)
        #expect(personne.masquee)
        #expect(personne.fonction == fonction && personne.nom == nom, "le libellé servi, tel quel")
        #expect(lu.confiable, "on confie de nouveau")
        #expect(lu.ficheACorriger == nil)
        #expect(SaisiePersonneExterieure(personne) == SaisiePersonneExterieure())
    }

    @Test(arguments: [#", "masquee": false"#, ""])
    func uneFicheLueSeCorrige(masquee: String) async throws {
        let lu = try #require(try await mesVigiks(vigikConfie("Proche", "Sacha EXEMPLE", masquee)).first)
        #expect(lu.personneExterieure?.masquee == false)
        #expect(lu.ficheACorriger == lu.personneExterieure)
        #expect(SaisiePersonneExterieure(lu.personneExterieure).nom == "Sacha EXEMPLE")
    }

    @Test func uneFicheSansNomOuIllisibleNEstPasUnePersonne() {
        let sansNom = #"[{"id": 3, "personne_exterieure": {"id": 1, "fonction": "Proche", "nom": ""}}]"#
        #expect(AccesServisAuDessus(corps: Data(sansNom.utf8)).personne(3) == nil)
        #expect(AccesServisAuDessus(corps: Data("pas du json".utf8)).personne(3) == nil)
        #expect(!AccesServisAuDessus(corps: nil).peutConfier(3))
    }

    @Test func leParcDuConseilLitLaPersonne() throws {
        let parc = try FixturesBadgesCS.parcLu()
        let confie = try #require(parc.first { $0.id == "telecommande-5" })
        #expect(confie.personneExterieure?.fonction == "Infirmière")
        #expect(parc.filter { $0.personneExterieure != nil }.count == 1, "les autres n'en ont pas")
    }
}

@Suite struct PersonneExterieureGesteTests {
    @Test func leGesteSuitLeDroitServiEtLaPorte() {
        #expect(badge().confiable)
        #expect(!badge(peutConfier: false).confiable, "le serveur ne le permet pas")
        #expect(!badge(statut: "perdu").confiable, "perdu : en main de personne")
        #expect(!badge(chezLocataire: true).confiable, "chez le locataire")
    }

    @Test func laSaisieExigeFonctionEtNomEtVideLesFacultatifs() {
        var saisie = SaisiePersonneExterieure()
        #expect(saisie.incomplete)
        saisie.fonction = "  Proche "
        saisie.nom = "   "
        #expect(saisie.incomplete, "un nom blanc ne compte pas")
        saisie.nom = " Sacha EXEMPLE "
        saisie.telephone = "  "
        saisie.courriel = " sacha@example.com "
        #expect(!saisie.incomplete)
        let envoyee = saisie.envoyee
        #expect(envoyee.fonction == "Proche")
        #expect(envoyee.nom == "Sacha EXEMPLE")
        #expect(envoyee.telephone == nil, "vidé : il s'efface")
        #expect(envoyee.courriel == "sacha@example.com")
    }

    @Test func laFicheServieSeCorrige() {
        let personne = PersonneExterieure(id: 4, fonction: "Infirmière", nom: "Camille EXEMPLE", telephone: nil,
                                          courriel: "c@example.com")
        let saisie = SaisiePersonneExterieure(personne)
        #expect(saisie.fonction == "Infirmière")
        #expect(saisie.telephone.isEmpty)
        #expect(saisie.courriel == "c@example.com")
    }

    @Test func confierEnvoieLeCorpsDuContrat() async throws {
        let route = "PUT /acces/telecommande/21/personne-exterieure"
        let serveur = ServeurParMethode([
            route: (.ok, #"{"id": 9, "fonction": "Artisan", "nom": "Sacha EXEMPLE"}"#)
        ])
        var saisie = SaisiePersonneExterieure()
        saisie.fonction = " Artisan"
        saisie.nom = "Sacha EXEMPLE "
        saisie.telephone = "01 99 00 00 21"
        var acces = badge(21)
        acces.type = TypeAcces.telecommande.rawValue
        try await ServiceAPI(transport: { _ in serveur }).confier(acces, a: saisie, dans: residence)
        #expect(serveur.routes == [route])
        let corps = try #require(serveur.corps(de: route))
        let lu = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
        #expect(lu["fonction"] as? String == "Artisan")
        #expect(lu["nom"] as? String == "Sacha EXEMPLE")
        #expect(lu["telephone"] as? String == "01 99 00 00 21")
        #expect(lu["courriel"] == nil || lu["courriel"] is NSNull, "vide : rien")
    }

    @Test func reprendreAttend204() async throws {
        let route = "DELETE /acces/vigik/12/personne-exterieure"
        let serveur = ServeurParMethode([route: (.noContent, "")])
        try await ServiceAPI(transport: { _ in serveur }).reprendre(badge(12), dans: residence)
        #expect(serveur.routes == [route])
    }

    @Test(arguments: [
        (HTTPResponse.Status.forbidden, "Seuls les copropriétaires du lot confient son badge"),
        (HTTPResponse.Status.unprocessableContent, "Un badge perdu n'est en main de personne"),
    ])
    func unRefusSeDitAvecLaPhraseDuServeur(statut: HTTPResponse.Status, phrase: String) async throws {
        let serveur = ServeurParMethode([
            "PUT /acces/vigik/11/personne-exterieure": (statut, #"{"detail": "\#(phrase)"}"#)
        ])
        var saisie = SaisiePersonneExterieure()
        saisie.fonction = "Proche"
        saisie.nom = "Sacha EXEMPLE"
        do {
            try await ServiceAPI(transport: { _ in serveur }).confier(badge(), a: saisie, dans: residence)
            Issue.record("le refus doit remonter")
        } catch {
            #expect(ErreurService.depuis(error).phrase == phrase)
        }
    }
}

@Suite struct PersonneExterieureSimuleeTests {
    @Test func confierPuisReprendreChangentLaListe() throws {
        let simules = AccesSimules()
        let onze = try #require(try simules.detenus(.vigik).first { $0.id == 11 })
        var saisie = SaisiePersonneExterieure()
        saisie.fonction = "Proche"
        saisie.nom = "Sacha EXEMPLE"
        try simules.confier(onze, a: saisie)
        #expect(try simules.detenus(.vigik).first { $0.id == 11 }?.personneExterieure?.nom == "Sacha EXEMPLE")
        try simules.reprendre(onze)
        #expect(try simules.detenus(.vigik).first { $0.id == 11 }?.personneExterieure == nil)
    }

    @Test func leServeurSimuleRefuseCommeLeServeur() throws {
        let simules = AccesSimules()
        let detenus = try simules.detenus(.vigik)
        var saisie = SaisiePersonneExterieure()
        saisie.fonction = "Proche"
        saisie.nom = "Sacha EXEMPLE"
        let perdu = try #require(detenus.first { $0.statut == "perdu" })
        #expect(throws: ErreurService.self) { try simules.confier(perdu, a: saisie) }
        let onze = try #require(detenus.first { $0.id == 11 })
    }

    @Test func perduLaFicheSEfface() throws {
        let simules = AccesSimules()
        let douze = try #require(try simules.detenus(.vigik).first { $0.id == 12 })
        #expect(douze.personneExterieure != nil)
        simules.signalerPerdu(douze)
        #expect(try simules.detenus(.vigik).first { $0.id == 12 }?.personneExterieure == nil)
    }
}
