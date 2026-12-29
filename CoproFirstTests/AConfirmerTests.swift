// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// « À confirmer » (coprofirst#4298, #881) : proposé quand le serveur le sert `a_proposer`, envoyé au-dessus du
// plancher ; la clôture qui en sort porte sa date de fin, à la règle du site (`champDateFin`).

private let maintenant = FormatsDuSite.lire("2027-01-10T11:00:00Z") ?? .now

private func residence(_ contrat: VersionContrat = .aConfirmer) -> Installation {
    Installation(
        adresse: URL(string: "https://aconfirmer.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func simule(_ contrat: VersionContrat = .aConfirmer) -> ServiceSimule {
    let service = ServiceSimule(delai: .zero)
    service.residenceServie.versionContrat = contrat.description
    return service
}

/// Le dossier 41 dans l'état donné, ouvert le 2 janvier 2027 ; mis à confirmer le 5, sauf `ne`.
private func dossier(_ statut: String = "a_confirmer", ne: Bool = false) throws -> DetailAffaire {
    let modele = try simule().detailSimule(41)
    var affaire = DetailAffaire(
        id: 41, numero: modele.numero, titre: modele.titre, description: modele.description,
        categorie: modele.categorie, statut: statut, urgente: false,
        creeLe: try #require(FormatsDuSite.lire("2027-01-02T10:00:00Z")), auteur: nil, lieu: nil, pieces: .aucune,
        suites: [], droits: modele.droits, epingle: false, archivee: false, fusionnee: false, perimetres: [],
        statutLibelle: "", suiviActualite: nil)
    affaire.referentiels = modele.referentiels
    affaire.aConfirmerLe = ne ? nil : FormatsDuSite.lire("2027-01-05T15:00:00Z")
    return affaire
}

private func saisie(_ affaire: DetailAffaire, vers statut: String) -> SaisieSuite {
    let closent = Set(affaire.referentiels.statuts.filter(\.clos).map(\.code))
    var saisie = SaisieSuite(
        affaire: affaire,
        fin: FinDeSuite(
            ouvert: affaire.creeLe, misAConfirmer: affaire.aConfirmerLe, closent: closent, maintenant: maintenant))
    saisie.statut = statut
    return saisie
}

/// Le corps JSON que `envoi` fait partir, par le vrai service.
private func corps(_ route: String, _ envoi: (ServiceAPI) async throws -> Void) async throws -> [String: Any] {
    let serveur = ServeurParMethode([route: (route.hasPrefix("POST") ? .created : .ok, "{}")])
    // La réponse servie ne se lit pas ici : la requête est partie, c'est elle qu'on juge.
    try? await envoi(ServiceAPI(transport: { _ in serveur }))
    let recu = try #require(serveur.corps(de: route))
    return try #require(try JSONSerialization.jsonObject(with: recu) as? [String: Any])
}

private func corps(_ saisie: SaisieSuite) async throws -> [String: Any] {
    try await corps("POST /tickets/41/evolutions") { try await $0.ajouterSuite(saisie, a: 41, dans: residence()) }
}

@Suite struct OffreDAConfirmerTests {
    /// `a_proposer` fait foi quand il est servi ; sinon `proposable`, comme avant.
    @Test func lEtatSePropose() throws {
        let servis = try FixturesReferentielsAffaires.lus(aConfirmer: true)
        #expect(servis.proposables.map(\.code)
            == ["ouvert", "en_ag", "en_cours", "chez_prestataire", "a_confirmer", "résolu", "annulé"])
        #expect(servis.statut(pourColonne: "cs")?.code == "ouvert", "le Kanban pose toujours « Ouvert »")
        let avant = try FixturesReferentielsAffaires.lus()
        #expect(!avant.statuts.contains { $0.code == "a_confirmer" })
        #expect(avant.proposables.count == 6)
    }

    /// Par le vrai service : le champ se relit dans le corps servi.
    @Test func leServiceRelitCeQuiEstAProposer() async throws {
        let route = "GET /tickets/referentiels"
        func lus(_ json: String) async throws -> ReferentielsAffaires {
            let serveur = ServeurParMethode([route: (.ok, json)])
            return try await ServiceAPI(transport: { _ in serveur }).referentiels(residence())
        }
        let json = FixturesReferentielsAffaires.referentiels
        #expect(try await lus(json).proposables.contains { $0.code == "a_confirmer" })
        let sansChamp = json.replacingOccurrences(of: #", "a_proposer": true"#, with: "")
            .replacingOccurrences(of: #", "a_proposer": false"#, with: "")
        #expect(try await lus(sansChamp).proposables.map(\.code)
            == ["ouvert", "en_ag", "en_cours", "chez_prestataire", "résolu", "annulé"])
        let illisible = json.replacingOccurrences(of: #""a_proposer": true"#, with: #""a_proposer": "oui""#)
        #expect(try await !lus(illisible).proposables.contains { $0.code == "a_confirmer" }, "illisible : fermé")
    }

    /// Le filtre Suivi range l'état sous « En cours », comme le site.
    @Test func leFiltreLeRangeEnCours() throws {
        var affaire = try #require(Apercu.affaires.first { $0.statut == "ouvert" })
        affaire.statut = "a_confirmer"
        let options = OptionDeSuivi.presentes(
            dans: [affaire], servis: try FixturesReferentielsAffaires.lus(aConfirmer: true).statuts)
        #expect(options.map(\.code) == ["en_cours"])
        #expect(StatutsAffaire.pastilles["a_confirmer"] == "badge-yellow")
    }
}

@Suite struct EnvoiDAConfirmerTests {
    @Test func laSuiteEnvoieLEtat() async throws {
        let envoye = try await corps(saisie(try dossier("en_cours"), vers: "a_confirmer"))
        #expect(envoye["nouveau_statut"] as? String == "a_confirmer")
        #expect(envoye["type"] as? String == "etat")
        #expect(envoye["date_fin"] == nil && envoye["stand_by"] == nil)
    }

    /// Un état que la résidence sert sans le proposer : gardé, il ne part pas ; le commentaire seul.
    @Test func unEtatNonProposeNePartPas() async throws {
        var saisie = SaisieSuite(affaire: try dossier("etat_neuf"))
        saisie.contenu = "Un mot."
        let envoye = try await corps(saisie)
        #expect(envoye["nouveau_statut"] == nil && envoye["type"] as? String == "commentaire")
        #expect(envoye["contenu"] != nil)
    }

    /// L'état et la pause partent ensemble : un seul ajout au corps généré.
    @Test func laPauseGardeeLAccompagne() async throws {
        let affaire = try dossier("en_cours")
        var saisie = SaisieSuite(affaire: affaire, pause: .offerte(pour: affaire, dans: residence()))
        saisie.statut = "a_confirmer"
        saisie.pause?.cochee = true
        saisie.contenu = "On attend le passage."
        let envoye = try await corps(saisie)
        #expect(envoye["nouveau_statut"] as? String == "a_confirmer")
        #expect(envoye["stand_by"] as? Bool == true)
        #expect(envoye["stand_by_reprise"] as? String == FormatsDuSite.jourISO(PauseDeSuite.premierJour()))
    }

    @Test func laCorrectionEtLeKanbanLEnvoientAussi() async throws {
        let correction = CorrectionSuite(suivi: .init(type: "etat", statut: "a_confirmer"))
        let corrige = try await corps("PATCH /tickets/41/evolutions/3") {
            _ = try await $0.corrigerSuite(correction, 3, de: 41, dans: residence())
        }
        #expect(corrige["nouveau_statut"] as? String == "a_confirmer" && corrige["type"] as? String == "etat")
        let affaire = try #require(Apercu.affaires.first { $0.id == 41 })
        let glisse = try await corps("POST /tickets/41/evolutions") {
            try await $0.deplacer(affaire, vers: "a_confirmer", dans: residence())
        }
        #expect(glisse["nouveau_statut"] as? String == "a_confirmer" && glisse["notifier"] as? Bool == false)
    }
}

@Suite struct DateDeFinTests {
    @Test func elleNeSOffreQuEnSortantDAConfirmer() throws {
        #expect(FinDeSuite.offerte(pour: try dossier(), dans: residence()) != nil)
        #expect(FinDeSuite.offerte(pour: try dossier("en_cours"), dans: residence()) == nil)
        #expect(FinDeSuite.offerte(pour: try dossier(), dans: residence(.standBy)) == nil, "installation antérieure")
        var lecteur = try dossier()
        lecteur.droits.changerEtat = false
        #expect(FinDeSuite.offerte(pour: lecteur, dans: residence()) == nil)
    }

    @Test func elleNeSeMontreQueSousUnEtatQuiClot() throws {
        for (statut, montree) in [("a_confirmer", false), ("en_cours", false), ("résolu", true), ("annulé", true)] {
            #expect(saisie(try dossier(), vers: statut).finMontree == montree, "\(statut)")
        }
    }

    /// Le jour de la mise à confirmer est proposé, et ne s'envoie pas : c'est celui du serveur.
    @Test func leJourProposeNePartPas() async throws {
        var saisie = saisie(try dossier(), vers: "résolu")
        #expect(FormatsDuSite.jourISO(try #require(saisie.fin?.jour)) == "2027-01-05")
        #expect(try await corps(saisie)["date_fin"] == nil)
        saisie.fin?.jour = maintenant
        let envoye = try await corps(saisie)
        #expect(envoye["date_fin"] as? String == "2027-01-10" && envoye["nouveau_statut"] as? String == "résolu")
    }

    /// Une date choisie, puis un état qui ne clôt plus : elle ne part pas.
    @Test func uneDateAbandonneeNePartPas() async throws {
        var saisie = saisie(try dossier(), vers: "résolu")
        saisie.fin?.jour = maintenant
        saisie.statut = "en_cours"
        #expect(try await corps(saisie)["date_fin"] == nil)
    }

    @Test func unDossierNeAConfirmerPartDeSonOuverture() throws {
        let fin = try #require(saisie(try dossier(ne: true), vers: "résolu").fin)
        #expect(FormatsDuSite.jourISO(fin.jour) == "2027-01-02" && fin.dOffice == "2027-01-02")
    }

    /// De l'ouverture à aujourd'hui, au jour de PARIS : 23 h 30 UTC, c'est déjà le lendemain.
    @Test func lesBornesSontDesJoursDeParis() throws {
        let tard = try #require(FormatsDuSite.lire("2027-01-09T23:30:00Z"))
        let ouvert = try #require(FormatsDuSite.lire("2027-01-01T23:30:00Z"))
        let fin = FinDeSuite(ouvert: ouvert, misAConfirmer: tard, closent: [], maintenant: tard)
        #expect(FormatsDuSite.jourISO(fin.bornes.lowerBound) == "2027-01-02")
        #expect(fin.bornes.contains(try #require(FormatsDuSite.lire("2027-01-01T23:00:00Z"))), "dès minuit à Paris")
        #expect(FormatsDuSite.jourISO(fin.bornes.upperBound) == "2027-01-10" && fin.dOffice == "2027-01-10")
    }

    /// L'horloge de l'appareil en retard sur le serveur ne renverse pas les bornes.
    @Test func uneHorlogeEnRetardNeRenversePasLesBornes() throws {
        let ouvert = try #require(FormatsDuSite.lire("2027-02-01T10:00:00Z"))
        let fin = FinDeSuite(ouvert: ouvert, misAConfirmer: nil, closent: [], maintenant: maintenant)
        #expect(fin.bornes.contains(fin.jour))
    }

    @Test func laFicheLitLaMiseAConfirmer() async throws {
        func lue(_ extra: String) async throws -> Date? {
            let serveur = ServeurParMethode([
                "GET /tickets/9": (.ok, ticketServi(9, extra)), "GET /tickets/9/evolutions": (.ok, "[]"),
                "GET /tickets/9/messages": (.ok, "[]"),
            ])
            return try await ServiceAPI(transport: { _ in serveur }).affaire(9, dans: residence()).aConfirmerLe
        }
        // Sans fuseau, comme le serveur l'écrit : UTC.
        let mise = FormatsDuSite.lire("2027-01-05T15:00:00Z")
        #expect(try await lue(#", "a_confirmer_le": "2027-01-05T15:00:00""#) == mise)
        #expect(try await lue(#", "a_confirmer_le": null"#) == nil)
        #expect(try await lue("") == nil, "installation antérieure")
    }

    @Test func leLibelleEstCeluiDuSite() {
        #expect(FinDeSuite.libelle == "Date de fin")
        #expect(Langue.texte("Date de fin", dans: .en) == "End date")
    }
}

/// Le faux serveur tient la règle du vrai (`utils/cloture_a_confirmer.py`).
@Suite struct AConfirmerSimuleTests {
    private let service = simule()

    private func ajouter(
        _ statut: String, _ regler: (inout SaisieSuite) -> Void = { _ in }
    ) async throws -> DetailAffaire {
        let affaire = try service.detailSimule(41)
        var saisie = SaisieSuite(affaire: affaire, fin: .offerte(pour: affaire, dans: residence()))
        saisie.statut = statut
        regler(&saisie)
        try await service.ajouterSuite(saisie, a: 41, dans: residence())
        return try service.detailSimule(41)
    }

    @Test func mettreAConfirmerPuisClore() async throws {
        let mise = try await ajouter("a_confirmer")
        #expect(mise.statutLibelle == "À confirmer" && mise.aConfirmerLe != nil)
        let close = try await ajouter("résolu") { $0.fin?.jour = mise.creeLe }
        let jour = FormatsDuSite.dateLongue(mise.creeLe)
        #expect(close.suites.last?.contenu?.contains("Date de fin : \(jour)") == true)
    }

    @Test func leServeurRefuseUneDateHorsBornes() async throws {
        _ = try await ajouter("a_confirmer")
        let phrase = "La date de fin se situe entre l'ouverture et aujourd'hui"
        await #expect(throws: ErreurService.refus(.init(phrase: phrase))) {
            _ = try await ajouter("résolu") { $0.fin?.jour = .now.addingTimeInterval(3 * 86_400) }
        }
        #expect(try service.detailSimule(41).statut == "a_confirmer")
    }
}
