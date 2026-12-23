// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Le bailleur remet et reprend un badge sous ses baux (#770, contrat 3.36.0) : qui décide s'écrit une fois, chacun par
// ses routes ; l'avis suit la réponse du serveur ; « 🪄 Auto » remet les recommandés ; le filtre cache sans décocher.

private func residence(_ contrat: VersionContrat = .badgesDesBaux) -> Installation {
    Installation(
        adresse: URL(string: "https://bailleur.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private func bail(_ statut: String = "actif", parLeConseil: Bool = false) -> Bail {
    var bail = Bail(id: 3, lotId: 31, statut: statut, dateEntree: "2025-09-01", objets: [])
    bail.accesParLeConseil = parLeConseil
    return bail
}

private func acces(
    _ numero: Int, lot: Int? = 31, chez: Bool = false, transferable: Bool = true, recommande: Bool = false
) -> AccesDuBail {
    AccesDuBail(
        numero: numero, type: "vigik", code: "X-\(numero)", statut: "actif", lotId: lot, lot: lot.map { "Lot \($0)" },
        chezLocataire: chez, bailId: chez ? 3 : nil, transferable: transferable, recommande: recommande)
}

/// Un badge servi (`AccesOut`), libre ou recommandé.
private func servi(_ numero: Int, recommande: Bool = false) -> String {
    #"{"id": \#(numero), "code": "X-\#(numero)", "type": "vigik", "lot_id": 31, "statut": "actif", "#
        + #""chez_locataire": false, "bail_id": null, "cree_le": "2025-01-10T09:00:00Z", "eligible_transfert": true, "#
        + #""recommande": \#(recommande)}"#
}

private let lire = "GET /bailleur/baux/3/acces"
private let remettre = "POST /bailleur/baux/3/transferer-acces"
private let rendre = "POST /bailleur/baux/3/recuperer-acces"
private let relire = "GET /bailleur/acces-des-baux"

extension AvisDuGeste {
    /// Ce que l'avis dit, avec son ton.
    fileprivate var dit: PhraseAvis? { texte.map { PhraseAvis(texte: $0, ton: ton) } }
}

@Suite struct QuiDecideDesBadgesTests {
    @Test func leBailleurDecideDeSesBauxEnCours() {
        #expect(LecteurDuBail.bailleur.decide(bail()) && LecteurDuBail.bailleur.decide(bail("en_cours_sortie")))
        #expect(!LecteurDuBail.bailleur.decide(bail("termine")))
        #expect(LecteurDuBail.bailleur.decide(bail(parLeConseil: true)), "ce que peut le conseil ne lui retire rien")
    }

    @Test func leConseilTantQuAucunCoproprietaireNEstInscrit() {
        #expect(!LecteurDuBail.conseil.decide(bail()))
        #expect(LecteurDuBail.conseil.decide(bail(parLeConseil: true)))
        #expect(!LecteurDuBail.conseil.decide(bail("termine", parLeConseil: true)))
    }
}

@Suite struct FiltreDesLotsSourceTests {
    private var choix: ChoixDesAcces {
        ChoixDesAcces(
            bail: BailDesBadges(bail(), dans: residence()), lectureSeule: false,
            liste: [
                acces(1, recommande: true), acces(2, lot: 15), acces(3), acces(4, lot: nil), acces(5, lot: 450),
            ])
    }

    @Test func lesLotsSourceSontCeuxDesBadges() {
        #expect(choix.lotsSource.map(\.id) == [31, 15, 450], "une fois chacun, sans celui qui n'en a pas")
        #expect(choix.lotsSource.first?.libelle == "Lot 31")
    }

    @Test func plusieursALaFoisEtTousSansFiltre() {
        #expect(choix.visibles([]).count == 5)
        #expect(choix.visibles([15, 450]).map(\.numero) == [2, 5])
        #expect(choix.visibles([99]).count == 5, "un lot parti de la liste ne la vide pas")
    }

    /// 🔴 Le recommandé caché par le filtre part quand même : le compte du bouton le dit.
    @Test func leFiltreCacheSansDecocher() {
        var choix = choix
        choix.basculer(acces(2, lot: 15))
        #expect(choix.visibles([15]).map(\.numero) == [2])
        #expect(choix.aTransferer.map(\.numero) == [1, 2])
    }
}

@MainActor
@Suite struct GestesDuBailleurTests {
    private func tenus(
        _ serveur: ServeurParMethode, _ avis: AvisDuGeste, contrat: VersionContrat = .badgesDesBaux
    ) -> BadgesSousLesBaux? {
        BadgesSousLesBaux(
            ServiceAPI(transport: { _ in serveur }), badges: BadgesDesBaux(), tenusPar: .bailleur,
            dans: residence(contrat), avis: avis, ouvrir: { _ in })
    }

    @Test func sousLaPorteAucunGeste() {
        #expect(tenus(ServeurParMethode([:]), AvisDuGeste(), contrat: .arrivants) == nil)
        #expect(tenus(ServeurParMethode([:]), AvisDuGeste(), contrat: .accesDuBail) != nil, "avant 3.41.0 aussi")
    }

    /// Un badge seul part, l'avis le nomme, et les badges se relisent.
    @Test func unBadgeSeulPuisLaRelecture() async throws {
        let serveur = ServeurParMethode([
            remettre: (.ok, "[\(servi(14))]"), rendre: (.ok, "[\(servi(14))]"), relire: (.ok, "[]"),
        ])
        let avis = AvisDuGeste()
        let sous = try #require(tenus(serveur, avis))
        await sous.deplacer(acces(14), .remettre, bail: bail())
        #expect(avis.dit == PhraseAvis(texte: TextesAccesDuBail.remis("X-14")))
        await sous.deplacer(acces(14, chez: true), .rendre, bail: bail())
        #expect(avis.dit == PhraseAvis(texte: TextesAccesDuBail.rendu("X-14")))
        #expect(serveur.routes == [remettre, relire, rendre, relire])
        let corps = try JSONSerialization.jsonObject(with: #require(serveur.corps(de: rendre))) as? [String: [Int]]
        #expect(corps == ["vigik_ids": [14], "tc_ids": []])
        #expect(!sous.badges.envoi)
    }

    /// 🔴 Rien n'est parti : la liste a changé, une réussite ne se dit pas.
    @Test func rienNEstPartiSeDit() async throws {
        let serveur = ServeurParMethode([remettre: (.ok, "[]"), rendre: (.ok, "[]"), relire: (.ok, "[]")])
        let avis = AvisDuGeste()
        let sous = try #require(tenus(serveur, avis))
        await sous.deplacer(acces(14), .remettre, bail: bail())
        #expect(avis.dit == PhraseAvis(texte: TextesAccesDuBail.aucunRemis, ton: .warning))
        await sous.deplacer(acces(14, chez: true), .rendre, bail: bail())
        #expect(avis.dit == PhraseAvis(texte: TextesAcces.aucunARecuperer, ton: .warning))
        #expect(TextesAccesDuBail.transferes(0) == TextesAccesDuBail.affectes(0))
        #expect(TextesAccesDuBail.transferes(2).ton == .success)
    }

    @Test func leRefusDuServeurSeLitTelQuel() async throws {
        let serveur = ServeurParMethode([
            remettre: (.badRequest, #"{"detail": "Déjà affecté à un autre bail"}"#), relire: (.ok, "[]"),
        ])
        let avis = AvisDuGeste()
        await (try #require(tenus(serveur, avis))).deplacer(acces(14), .remettre, bail: bail())
        #expect(avis.dit == PhraseAvis(texte: "Déjà affecté à un autre bail", ton: .error))
    }

    /// « 🪄 Auto » : les recommandés seuls ; l'avis compte ceux que le serveur a RENDUS, pas ceux demandés.
    @Test func autoRemetLesRecommandes() async throws {
        let liste = [servi(11, recommande: true), servi(12), servi(13, recommande: true)].joined(separator: ",")
        let serveur = ServeurParMethode([
            lire: (.ok, "[\(liste)]"), remettre: (.ok, "[\(servi(11))]"), relire: (.ok, "[]"),
        ])
        let avis = AvisDuGeste()
        await (try #require(tenus(serveur, avis))).affecterLesRecommandes(bail())
        #expect(serveur.routes == [lire, remettre, relire])
        let corps = try JSONSerialization.jsonObject(with: #require(serveur.corps(de: remettre))) as? [String: [Int]]
        #expect(corps == ["vigik_ids": [11, 13], "tc_ids": []])
        #expect(avis.dit == TextesAccesDuBail.affectes(1))
        #expect(TextesAccesDuBail.affectes(1).texte == "1 accès affecté automatiquement")
        #expect(TextesAccesDuBail.affectes(2).texte == "2 accès affectés automatiquement")
    }

    @Test func autoSansRecommandeNeRemetRien() async throws {
        let serveur = ServeurParMethode([lire: (.ok, "[\(servi(12))]"), relire: (.ok, "[]")])
        let avis = AvisDuGeste()
        await (try #require(tenus(serveur, avis))).affecterLesRecommandes(bail())
        #expect(serveur.routes == [lire, relire])
        #expect(avis.dit == PhraseAvis(texte: TextesAccesDuBail.rienAAffecter, ton: .info))
    }

    /// Une résidence qui ne sert pas les badges sous les baux : rien ne se relit, mais l'historique ouvert, si.
    @Test func sousTroisQuaranteEtUnLHistoriqueSeRelit() async throws {
        let serveur = ServeurParMethode([:])
        let sous = try #require(tenus(serveur, AvisDuGeste(), contrat: .accesDuBail))
        await sous.relire()
        #expect(sous.badges.version == 1 && serveur.routes.isEmpty)
    }
}

/// L'API simulée juge les accès du bailleur comme le serveur.
@Suite struct AccesSimulesDuBailleurTests {
    @Test func reprendrePuisRemettre() throws {
        let magasin = AccesSimules()
        let depart = try magasin.candidats(pour: bail())
        #expect(Set(depart.compactMap(\.lotId)) == [31, 15, 450], "ceux de tous ses lots")
        #expect(depart.filter(\.recommande).isEmpty, "le badge du lot est déjà chez le locataire")
        #expect(try magasin.recuperer(BadgesDesignes([acces(11)]), bail: 3).isEmpty, "il n'est pas à ce bail")
        #expect(try magasin.recuperer(BadgesDesignes([acces(14)]), bail: 3).map(\.id) == [14])
        #expect(try magasin.sousLeBail(bail()).filter(\.recommande).map(\.numero) == [14])
        #expect(try magasin.remettre(BadgesDesignes([acces(14)]), a: bail()).map(\.bailId) == [3])
        #expect(throws: ErreurService.self) { try magasin.remettre(BadgesDesignes([acces(13)]), a: bail()) }
    }
}
