// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import Testing

@testable import CoproFirst

// La mesure d'audience de la TV d'un compte (#456, serveur coprofirst#3195) : sa classe, son
// porteur, sa porte — et jamais un écran de hall d'avant la coupure (#464).

@MainActor
struct MesureDeLaTVTests {
    /// Une TV appairée, sur une résidence qui sert `contrat` — le plancher, lu généré —, et ce
    /// qu'elle envoie.
    private func hall(
        contrat: String = VersionContrat.plancher.description, serveur: ServeurDeLaMesure = ServeurDeLaMesure()
    ) -> HallTV {
        let coffre = CoffreEnMemoire()
        let residence = LancementTVSimule.residence(contrat: contrat)
        MemoireEcran(coffre: coffre).ranger(.init(residence: residence, jeton: "secret-tv"))
        return HallTV(service: ServiceEcranAPI(transport: serveur), memoire: MemoireEcran(coffre: coffre))
    }

    @Test func laCibleTVSeDeclareAppleTV() {
        #expect(AppareilAudience.deCetAppareil == .appleTv)
        #expect(hall().audience.appareil == .appleTv)
    }

    /// Le lot part à la collecte, sous `/api`, avec le jeton de la TV en porteur, le canal de
    /// l'app et la classe `apple_tv` — et le chemin du Fil sur le site.
    @Test func laTVDUnCompteEnvoieSonFilAvecSonJeton() async throws {
        let serveur = ServeurDeLaMesure()
        let hall = hall(serveur: serveur)
        let fil = try #require(CheminDuSite.fil)
        #expect(fil == "/tableau-de-bord")
        hall.audience.noter(fil)
        await hall.audience.vider()
        let recue = try #require(serveur.recues.first)
        #expect(serveur.recues.count == 1)
        #expect(recue.operation == "post_telemetry_collect")
        #expect(recue.chemin == "/telemetry/collect")
        #expect(recue.base.hasPrefix("https://tilleuls.example.com/api"), "sous `/api`, sur l'hôte de la TV")
        #expect(recue.autorisation == "Bearer secret-tv")
        #expect(recue.lot?["canal"] as? String == "ios")
        #expect(recue.lot?["appareil"] as? String == "apple_tv")
        #expect(recue.pages == ["/tableau-de-bord"])
    }

    /// Un écran de hall gardé d'avant la coupure (#464) n'envoie RIEN : son jeton n'a pas de
    /// compte, et le serveur le refuse partout. Il ne se relit pas en TV du compte
    /// (`MemoireEcran.perime`) : la TV redemande un code, rien à mesurer.
    @Test func unEcranDeHallDAvantLaCoupureNEnvoieRien() async throws {
        let serveur = ServeurDeLaMesure()
        let coffre = CoffreEnMemoire()
        let residence = try #require(
            String(bytes: JSONEncoder().encode(LancementTVSimule.residence), encoding: .utf8))
        let blob = #"{"portee":"ecran","residence":\#(residence),"jeton":"secret-ecran"}"#
        coffre.ranger(Data(blob.utf8), "ecran-de-hall")
        let hall = HallTV(
            entree: EntreeTV(service: DecouverteFixe(LancementTVSimule.residence)),
            service: ServiceEcranAPI(transport: serveur), memoire: MemoireEcran(coffre: coffre))
        #expect(hall.appaire == nil)
        hall.audience.noter("/tableau-de-bord")
        await hall.audience.vider()
        #expect(serveur.recues.isEmpty)
        #expect(hall.audience.file.isEmpty)
    }

    /// Une version gardée sous le plancher (sous 2.19.0, le serveur ignore le porteur et le lot
    /// serait ANONYME, sans le refus du compte ; le plancher est plus haut depuis #473) : la TV
    /// n'envoie rien — une version illisible non plus.
    @Test(arguments: ["2.18.0", "illisible"])
    func sousLePlancherLaTVNEnvoieRien(contrat: String) async {
        let serveur = ServeurDeLaMesure()
        let hall = hall(contrat: contrat, serveur: serveur)
        hall.audience.noter("/tableau-de-bord")
        await hall.audience.vider()
        #expect(serveur.recues.isEmpty)
    }

    /// Un refus de la mesure (401 d'un jeton retiré, 403) reste à la mesure : la TV ne se
    /// désappaire pas pour une page vue — seule une lecture refusée le fait.
    @Test(arguments: [401, 403])
    func unRefusDeLaMesureNeDesappairePas(statut: Int) async {
        let serveur = ServeurDeLaMesure(statut: .init(code: statut))
        let hall = hall(serveur: serveur)
        hall.audience.noter("/tableau-de-bord")
        await hall.audience.vider()
        #expect(serveur.recues.count == 1)
        #expect(hall.appaire != nil, "l'appairage reste")
    }

    /// Désappairée, la TV jette ce qu'elle n'a pas envoyé.
    @Test func desappaireeLaTVJetteSaFile() async {
        let serveur = ServeurDeLaMesure()
        let hall = hall(serveur: serveur)
        hall.audience.noter("/tableau-de-bord")
        hall.retirer()
        await hall.audience.vider()
        #expect(serveur.recues.isEmpty)
    }

    /// Une TV appairée sous le plancher, sur un serveur mis à jour depuis : la version se relit à
    /// l'entrée en diffusion, se garde, et la mesure part — l'appairage reste le même.
    @Test func laVersionSeRelitEtOuvreLaMesure() async throws {
        let serveur = ServeurDeLaMesure()
        let coffre = CoffreEnMemoire()
        MemoireEcran(coffre: coffre).ranger(
            .init(residence: LancementTVSimule.residence(contrat: "2.18.0"), jeton: "secret-tv"))
        let entree = EntreeTV(service: DecouverteFixe(LancementTVSimule.residence))
        let hall = HallTV(
            entree: entree, service: ServiceEcranAPI(transport: serveur), memoire: MemoireEcran(coffre: coffre))
        hall.audience.noter("/tableau-de-bord")
        #expect(hall.audience.file.isEmpty, "sous la porte, rien ne se note")
        await hall.relireLaVersion()
        let plancher = VersionContrat.plancher.description
        #expect(hall.appaire?.residence.versionContrat == plancher)
        #expect(MemoireEcran(coffre: coffre).lire()?.residence.versionContrat == plancher, "gardée au Trousseau")
        #expect(hall.appaire?.jeton == "secret-tv")
        hall.audience.noter("/tableau-de-bord")
        await hall.audience.vider()
        #expect(serveur.recues.count == 1)
    }
}
