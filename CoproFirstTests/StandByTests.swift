// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Le stand-by d'un dossier (coprofirst#4298, #879) : servi et envoyé au-dessus du plancher. La règle d'envoi
// est celle du site (`champsStandBy`), le droit celui que le serveur sert, la date un jour de Paris.

private let demain = FormatsDuSite.jourISO(PauseDeSuite.premierJour())
private let lointain = "2199-01-15"

private func residence(_ contrat: VersionContrat = .standBy) -> Installation {
    Installation(
        adresse: URL(string: "https://standby.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func dossier(standBy: String? = nil) throws -> DetailAffaire {
    var affaire = try ServiceSimule(delai: .zero).detailSimule(41)
    affaire.standByReprise = standBy
    return affaire
}

/// La saisie d'une Suite sur un dossier en stand-by jusqu'à `standBy`, comme la feuille l'ouvre.
private func saisie(standBy: String? = nil) throws -> SaisieSuite {
    let affaire = try dossier(standBy: standBy)
    return SaisieSuite(affaire: affaire, pause: try #require(.offerte(pour: affaire, dans: residence())))
}

/// Le corps JSON que la Suite envoie, par le vrai service.
private func corps(_ saisie: SaisieSuite) async throws -> [String: Any] {
    let route = "POST /tickets/41/evolutions"
    let serveur = ServeurParMethode([route: (.created, "{}")])
    // La réponse servie ne se lit pas ici : la requête est partie, c'est elle qu'on juge.
    try? await ServiceAPI(transport: { _ in serveur }).ajouterSuite(saisie, a: 41, dans: residence())
    let recu = try #require(serveur.corps(de: route))
    return try #require(try JSONSerialization.jsonObject(with: recu) as? [String: Any])
}

@Suite struct EnvoiDuStandByTests {
    @Test func mettreEnPauseEnvoieLaCaseEtLeJour() async throws {
        var saisie = try saisie()
        saisie.pause?.cochee = true
        #expect(!saisie.prete, "le serveur demande un commentaire")
        saisie.contenu = "On attend le devis."
        #expect(saisie.prete)
        let envoye = try await corps(saisie)
        #expect(envoye["stand_by"] as? Bool == true)
        #expect(envoye["stand_by_reprise"] as? String == demain)
        #expect(envoye["type"] as? String == "commentaire")
        #expect(envoye["nouveau_statut"] == nil)
    }

    @Test func leverEnvoieFauxSansDate() async throws {
        var saisie = try saisie(standBy: lointain)
        #expect(saisie.pause?.cochee == true, "la case part de ce qui est servi")
        saisie.pause?.cochee = false
        saisie.contenu = "Le devis est là."
        let envoye = try await corps(saisie)
        #expect(envoye["stand_by"] as? Bool == false)
        #expect(envoye["stand_by_reprise"] == nil)
    }

    @Test func sansToucherLaCaseRienNePart() async throws {
        for standBy in [nil, lointain] {
            var saisie = try saisie(standBy: standBy)
            saisie.contenu = "Un mot."
            let envoye = try await corps(saisie)
            #expect(envoye["stand_by"] == nil && envoye["stand_by_reprise"] == nil)
        }
    }

    @Test func unAutreJourRepart() throws {
        var saisie = try saisie(standBy: lointain)
        saisie.pause?.reprise = try #require(FormatsDuSite.lire("2199-02-01"))
        #expect(saisie.pauseEnvoyee == .init(standBy: true, standByReprise: "2199-02-01"))
    }

    /// Un nouvel état lève la pause au serveur : la case se décoche, et rien ne part ; gardée, elle se repose.
    @Test func unNouvelEtatDecocheLaPause() throws {
        var saisie = try saisie(standBy: lointain)
        saisie.statut = "chez_prestataire"
        #expect(saisie.pause?.cochee == false)
        #expect(saisie.pauseEnvoyee == nil && saisie.prete, "un nouvel état suffit")
        saisie.pause?.cochee = true
        #expect(saisie.pauseEnvoyee == .init(standBy: true, standByReprise: lointain))
        #expect(!saisie.prete, "la reposer demande un commentaire")
        saisie.statut = saisie.statutActuel
        #expect(saisie.pause?.cochee == true && saisie.pauseEnvoyee == nil, "l'état d'origine rend la case d'origine")
    }

    /// L'état d'origine rend la case d'origine, même décochée.
    @Test func revenirSansPauseLaisseLaCaseVide() throws {
        var saisie = try saisie()
        saisie.statut = "chez_prestataire"
        saisie.pause?.cochee = true
        saisie.statut = saisie.statutActuel
        #expect(saisie.pause?.cochee == false)
    }

    @Test func unEtatQuiClotCacheLaCase() throws {
        var saisie = try saisie()
        let servis = try dossier().referentiels
        #expect(saisie.pauseMontree(servis))
        saisie.statut = "résolu"
        #expect(!saisie.pauseMontree(servis))
    }
}

@Suite struct OffreDuStandByTests {
    @Test func laCaseSOffreAuConseilDerriereSaPorte() throws {
        let affaire = try dossier()
        #expect(PauseDeSuite.offerte(pour: affaire, dans: residence()) != nil)
        #expect(PauseDeSuite.offerte(pour: affaire, dans: residence(.plancher)) == nil, "installation antérieure")
    }

    /// L'auteur résident peut changer l'état de son dossier (`peut_changer_etat`) : cela n'ouvre pas la case.
    @Test func laCaseNeSOffrePasAUnResidentQuiPeutChangerLEtat() throws {
        var affaire = try dossier()
        let servis = affaire.referentiels
        affaire.referentiels = ReferentielsAffaires(
            colonnes: servis.colonnes, statuts: servis.statuts, categories: servis.categories.filter { !$0.reservee })
        #expect(affaire.droits.changerEtat)
        #expect(PauseDeSuite.offerte(pour: affaire, dans: residence()) == nil)
    }

    /// Le premier jour offert est demain À PARIS, même quand l'appareil ou UTC sont encore la veille.
    @Test func lePremierJourEstDemainAParis() throws {
        let tardParis = try #require(FormatsDuSite.lire("2027-01-09T23:30:00Z"))
        #expect(FormatsDuSite.jourISO(PauseDeSuite.premierJour(tardParis)) == "2027-01-11")
        let pause = PauseDeSuite(actuelle: "2027-01-15", maintenant: tardParis)
        #expect(pause.cochee && pause.jour == "2027-01-15", "le jour servi repart tel quel")
        #expect(!PauseDeSuite(actuelle: "2027-01-10", maintenant: tardParis).cochee, "une reprise atteinte est finie")
    }
}

@Suite struct LectureDuStandByTests {
    private func detail(_ extra: String) async throws -> DetailAffaire {
        let serveur = ServeurParMethode([
            "GET /tickets/9": (.ok, ticketServi(9, extra)), "GET /tickets/9/evolutions": (.ok, "[]"),
            "GET /tickets/9/messages": (.ok, "[]"),
        ])
        return try await ServiceAPI(transport: { _ in serveur }).affaire(9, dans: residence())
    }

    @Test func laFicheLitLeJourServi() async throws {
        #expect(try await detail(#", "stand_by_reprise": "2199-01-15""#).standByReprise == lointain)
        #expect(try await detail(#", "stand_by_reprise": null"#).standByReprise == nil)
        #expect(try await detail("").standByReprise == nil, "installation antérieure")
        #expect(try await detail(#", "stand_by_reprise": 7"#).standByReprise == nil, "illisible : lui seul s'éteint")
    }

    @Test func laListeLitLeJourServi() async throws {
        let liste = "[\(ticketServi(9, #", "stand_by_reprise": "2199-01-15""#)), \(ticketServi(10))]"
        let serveur = ServeurParMethode(["GET /tickets": (.ok, liste)])
        let lues = try await ServiceAPI(transport: { _ in serveur }).affaires(residence())
        #expect(lues.first { $0.id == 9 }?.standByReprise == lointain)
        #expect(lues.first { $0.id == 10 }?.standByReprise == nil)
    }

    @Test func leFilLitLeJourServi() throws {
        var element = Apercu.fil[0]
        element.poser(MetaDuFil(json: #"{"affaire": {"statut": "en_cours", "stand_by_reprise": "2199-01-15"}}"#))
        #expect(element.standByReprise == lointain)
        element.poser(MetaDuFil(json: #"{"affaire": {"statut": "en_cours", "stand_by_reprise": 7}}"#))
        #expect(element.standByReprise == nil)
        #expect(element.echeance == nil || element.cible != nil, "le reste du Fil se lit")
    }

    @Test func laPastilleDitLeJourDuSite() {
        #expect(TextesStandBy.jusquAu(lointain) == "Stand-by jusqu’au 15 janv. 2199")
        #expect(Langue.texte("En stand-by", dans: .en) == "On hold")
        #expect(Langue.texte("Date de reprise", dans: .en) == "Resume date")
    }
}

/// Le faux serveur tient la règle du vrai (`utils/stand_by.py`).
@Suite struct StandBySimuleTests {
    private let service = ServiceSimule(delai: .zero)

    private func ajouter(_ regler: (inout SaisieSuite) -> Void) async throws -> DetailAffaire {
        let affaire = try service.detailSimule(41)
        var saisie = SaisieSuite(affaire: affaire, pause: .offerte(pour: affaire, dans: residence()))
        regler(&saisie)
        try await service.ajouterSuite(saisie, a: 41, dans: residence())
        return try service.detailSimule(41)
    }

    @Test func poserLeverEtChangerDEtat() async throws {
        let posee = try await ajouter {
            $0.pause?.cochee = true
            $0.contenu = "On attend le devis."
        }
        #expect(posee.standByReprise == demain)
        #expect(posee.suites.last?.contenu?.contains("En stand-by jusqu'au") == true)
        let levee = try await ajouter {
            $0.pause?.cochee = false
            $0.contenu = "Il est là."
        }
        #expect(levee.standByReprise == nil)
        #expect(levee.suites.last?.contenu?.contains("Fin du stand-by") == true)
        _ = try await ajouter {
            $0.pause?.cochee = true
            $0.contenu = "Encore."
        }
        #expect(try await ajouter { $0.statut = "chez_prestataire" }.standByReprise == nil, "un nouvel état la lève")
    }

    @Test func sansCommentaireLeServeurRefuse() async throws {
        await #expect(throws: ErreurService.refus(.init(phrase: "Le stand-by demande un commentaire"))) {
            _ = try await ajouter { $0.pause?.cochee = true }
        }
        #expect(try service.detailSimule(41).standByReprise == nil)
    }
}

/// Glisser une carte au Kanban change son état : la pause tombe aussitôt, à l'écran comme au serveur.
@MainActor
@Test func glisserUneCarteLeveSaPause() async throws {
    let etat = EtatAffaires()
    let service = ServiceSimule(delai: .zero)
    await etat.charger(ServiceSimule.residence, avec: service)
    let affaire = try #require(etat.affaires.first { $0.standByReprise != nil })
    let vers = try #require(
        etat.referentiels?.statuts.first { $0.proposable && $0.colonne != nil && $0.colonne != affaire.colonne })
    await etat.deplacer(affaire, vers: vers, dans: ServiceSimule.residence, avec: service)
    let deplacee = try #require(etat.affaires.first { $0.id == affaire.id })
    #expect(deplacee.statut == vers.code && deplacee.standByReprise == nil)
}
