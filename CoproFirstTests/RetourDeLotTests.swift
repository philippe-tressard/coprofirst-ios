// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// Rendre un lot, le retirer, commenter un bail (#820, coprofirst#4055, contrat 4.18.0) : chacun par SA route, aucune
// sous la porte, un échec ne se rend jamais comme un vide, et le mot écrit ne se perd pas.

private func residence(_ contrat: VersionContrat = .retourDeLot) -> Installation {
    Installation(
        adresse: URL(string: "https://retour.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat.description)
}

private typealias Fixtures = FixturesRetourDeLot
private let camille = LocataireSansBail(lot: 417, lotNom: "Local à vélos (lot 417)", id: 82, nom: "Camille EXEMPLE")

@MainActor
@Suite struct RetourDeLotTests {
    private let etat = EtatDesRetours()
    private let avis = AvisDuGeste()

    private func retours(
        _ servis: [String: (HTTPResponse.Status, String)], _ lecteur: LecteurDesBaux
    ) throws -> (RetoursDeLots, ServeurParMethode) {
        let serveur = ServeurParMethode(servis)
        let retours = RetoursDeLots(
            ServiceAPI(transport: { _ in serveur }), etat: etat, tenusPar: lecteur, dans: residence(), avis: avis)
        return (try #require(retours), serveur)
    }

    private func corps(_ serveur: ServeurParMethode, _ route: String) throws -> [String: String] {
        let octets = try #require(serveur.corps(de: route))
        let lu = try #require(try JSONSerialization.jsonObject(with: octets) as? [String: Any])
        return lu.compactMapValues { $0 as? String }
    }

    // MARK: - La porte

    @Test(arguments: LecteurDesBaux.allCases)
    func sousLaPorteAucunGeste(_ lecteur: LecteurDesBaux) {
        let fermee = residence(.historiqueDuBail)
        #expect(RetoursDeLots(ServiceAPI(), etat: etat, tenusPar: lecteur, dans: fermee, avis: avis) == nil)
        #expect(RetoursDeLots(nil, etat: etat, tenusPar: lecteur, dans: residence(), avis: avis) == nil)
    }

    @Test func lesDeuxServicesSavent() {
        let _: any ServiceRetourDeLot = ServiceAPI()
        let _: any ServiceRetourDeLot = ServiceSimule()
    }

    // MARK: - Le locataire

    @Test func leServeurDitCeQuiSeRend() async throws {
        let (retours, serveur) = try retours(["GET /bailleur/mes-lots-a-rendre": (.ok, Fixtures.aRendre)], .locataire)
        #expect(!retours.peutRendre(450), "pas encore lu : aucun geste")
        await retours.relire()
        #expect(serveur.routes == ["GET /bailleur/mes-lots-a-rendre"])
        #expect(!retours.peutRendre(15) && retours.refus(15)?.hasPrefix("C'est votre seul logement") == true)
        #expect(retours.peutRendre(450) && retours.refus(450) == nil)
        #expect(retours.peutRendre(460), "un lot loué sans bail aussi")
        #expect(!retours.peutRendre(999) && retours.refus(999) == nil)
    }

    /// Pour qui ne loue qu'un lot, la question ne se pose pas : le refus servi se tait.
    @Test func leRefusDUnSeulLotSeTait() async throws {
        let seul = #"[{"lot_id": 15, "bail_id": 3, "peut_rendre": false, "refus": "C'est votre seul lot"}]"#
        let (retours, _) = try retours(["GET /bailleur/mes-lots-a-rendre": (.ok, seul)], .locataire)
        await retours.relire()
        #expect(!retours.peutRendre(15) && retours.refus(15) == nil)
    }

    @Test func rendreEnvoieLeMotifEtLeMot() async throws {
        let route = "POST /bailleur/mes-lots-loues/450/rendre"
        let (retours, serveur) = try retours([route: (.noContent, "")], .locataire)
        var saisie = SaisieDuGeste(.rendre(lot: 450, nom: "Place 5"))
        saisie.motif = .jamaisRemis
        saisie.commentaire = "  Je n'ai pas les clés.\n"
        try await retours.envoyer(saisie)
        #expect(try corps(serveur, route) == ["motif": "jamais_remis", "commentaire": "Je n'ai pas les clés."])
        #expect(etat.version == 1, "les lots rendus se relisent")
        saisie.commentaire = "  "
        try await retours.envoyer(saisie)
        #expect(try corps(serveur, route)["commentaire"] == nil, "sans mot, aucun commentaire")
    }

    /// Un échec garde ce qui était lu, et se dit.
    @Test func unEchecGardeCeQuiEtaitLu() async throws {
        let (lus, _) = try retours(["GET /bailleur/mes-lots-a-rendre": (.ok, Fixtures.aRendre)], .locataire)
        await lus.relire()
        let (sourds, _) = try retours([:], .locataire)
        await sourds.relire()
        #expect(sourds.peutRendre(450))
        #expect(avis.texte != nil, "l'échec se dit")
    }

    // MARK: - Le bailleur

    /// « Pas lus » n'est pas « aucun » : la vue ne dit alors aucun lot vacant.
    @Test func lesLocatairesSansBailIllisiblesSeDisent() async throws {
        let (sourds, _) = try retours([:], .bailleur)
        await sourds.relire()
        #expect(etat.sansBail == nil && etat.echecSansBail != nil)
        let (lus, _) = try retours(["GET /bailleur/locataires-sans-bail": (.ok, Fixtures.sansBail)], .bailleur)
        await lus.relire()
        #expect(etat.sansBail?.map(\.lot) == [417] && etat.echecSansBail == nil)
        await sourds.relire()
        #expect(etat.sansBail?.map(\.lot) == [417] && etat.echecSansBail == nil, "ce qui était lu reste")
    }

    @Test func retirerNommeLeLotEtLaPersonne() async throws {
        let route = "POST /bailleur/lots/417/locataires/82/retirer"
        let (retours, serveur) = try retours([route: (.noContent, "")], .bailleur)
        try await retours.envoyer(SaisieDuGeste(.retirer(camille)))
        #expect(serveur.routes == [route])
        #expect(try corps(serveur, route).isEmpty)
    }

    /// « Tirer pour actualiser » relit aussi ce que l'autre partie a rendu ou retiré entre-temps.
    @Test func lEcranReluRelitLesLotsRendus() async {
        let ecran = EtatAcces()
        await ecran.charger(residence(), avec: ServiceSimule(), droits: DroitsAcces(nil))
        let avant = ecran.retours.version
        await ecran.charger(residence(), avec: ServiceSimule(), droits: DroitsAcces(nil))
        #expect(ecran.retours.version > avant)
    }

    // MARK: - Les trois lecteurs

    @Test(arguments: [
        (LecteurDesBaux.conseil, "arrivants", "lots-rendus-du-conseil"), (.bailleur, "baux", "lots-rendus"),
        (.locataire, "mes-locations", "mes-lots-rendus"),
    ])
    func chacunParSesRoutes(_ lecteur: LecteurDesBaux, _ baux: String, _ rendus: String) async throws {
        let (commenter, lire) = ("POST /bailleur/\(baux)/3/commentaires", "GET /bailleur/\(rendus)")
        let (retours, serveur) = try retours(
            [commenter: (.noContent, ""), lire: (.ok, Fixtures.rendus)], lecteur)
        var saisie = SaisieDuGeste(.commenter(bail: 3, lot: nil))
        saisie.commentaire = "Vu ensemble."
        try await retours.envoyer(saisie)
        #expect(try corps(serveur, commenter) == ["commentaire": "Vu ensemble."])
        #expect(etat.commentes == [3: 1] && etat.version == 0, "l'historique de CE bail seul se relit")
        let lus = try await retours.rendus()
        #expect(lus.map(\.lot) == ["Place 5 & 6 (lot 450)"])
        #expect(lus[0].historique[0].commentaire == "Je n'ai jamais reçu les clés de cette place.")
        #expect(serveur.routes == [commenter, lire])
    }

    /// Un refus remonte avec la phrase du serveur, et rien ne se note comme fait.
    @Test(arguments: [GesteCommente.rendre(lot: 15, nom: "Lot"), .retirer(camille), .commenter(bail: 3, lot: nil)])
    func unRefusRemonte(_ geste: GesteCommente) async throws {
        let refus = (HTTPResponse.Status.conflict, #"{"detail": "Voyez avec le conseil syndical"}"#)
        let (retours, _) = try retours(
            [
                "POST /bailleur/mes-lots-loues/15/rendre": refus,
                "POST /bailleur/lots/417/locataires/82/retirer": refus,
                "POST /bailleur/baux/3/commentaires": refus,
            ], .bailleur)
        var saisie = SaisieDuGeste(geste)
        saisie.motif = .rendu
        saisie.commentaire = "Un mot."
        do {
            try await retours.envoyer(saisie)
            Issue.record("le refus doit remonter")
        } catch {
            #expect(ErreurService.depuis(error).phrase == "Voyez avec le conseil syndical")
        }
        #expect(etat.version == 0 && etat.commentes.isEmpty)
    }
}

@Suite struct SaisieDuGesteTests {
    @Test func ceQuiManqueSeDit() {
        var rendre = SaisieDuGeste(.rendre(lot: 1, nom: "Lot"))
        #expect(rendre.manque == TextesRetourDeLot.choisirUnMotif)
        rendre.motif = .rendu
        #expect(rendre.manque == nil, "le commentaire est facultatif")
        #expect(SaisieDuGeste(.retirer(camille)).manque == nil)
        var commenter = SaisieDuGeste(.commenter(bail: 3, lot: nil))
        commenter.commentaire = " \n"
        #expect(commenter.manque == TextesRetourDeLot.ecrireUnCommentaire)
        commenter.commentaire = "Vu."
        #expect(commenter.manque == nil)
    }

    /// Le serveur compte des caractères Unicode : un émoji composé en fait plusieurs, et ne se coupe pas.
    @Test func leCommentaireTientDansLaBorne() {
        let limite = LimitesDuCommentaire.caracteres
        #expect(SaisieDuGeste.borne(String(repeating: "é", count: limite)).count == limite)
        #expect(SaisieDuGeste.borne(String(repeating: "a", count: limite + 1)).count == limite)
        let familles = SaisieDuGeste.borne(String(repeating: "👨‍👩‍👧", count: limite))
        #expect(familles.unicodeScalars.count <= limite && familles.allSatisfy { $0 == "👨‍👩‍👧" })
    }

    @Test func leCommentaireServiSeLit() throws {
        let gestes = try FixturesHistoriqueDuBail.lus(
            #"[{"texte": "Commentaire", "commentaire": "Vu.", "le": "2026-12-20T17:40:00Z"}]"#)
        #expect(gestes[0].commentaire == "Vu.")
        #expect(try FixturesHistoriqueDuBail.lus(FixturesHistoriqueDuBail.gestes).allSatisfy { $0.commentaire == nil })
    }

    @Test func lAnglaisEstCeluiDuSite() {
        #expect(Langue.texte("Rendre ce lot", dans: .en) != "Rendre ce lot")
        #expect(Langue.texte("Commentaire ajouté", dans: .en) == "Comment added")
    }
}
