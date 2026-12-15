// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// La mesure d'audience de l'app (coprofirst#2726) : ce qui se note, quand ça part, ce qui
// ne part jamais — et ce que le corps envoyé porte.

/// Un service qui garde chaque lot reçu, par résidence ; `echoue` : il lève à chaque envoi.
private actor Enregistreur: ServiceAudience {
    /// Un lot reçu : à quelle résidence, quelles pages, de quel appareil.
    struct Lot {
        let hote: String
        let pages: [String]
        let appareil: AppareilAudience
    }
    private(set) var lots: [Lot] = []
    let echoue: Bool

    init(echoue: Bool = false) { self.echoue = echoue }

    func envoyer(_ pages: [String], appareil: AppareilAudience, a installation: Installation) async throws {
        lots.append(Lot(hote: installation.hote, pages: pages, appareil: appareil))
        if echoue { throw ErreurService.inattendue(500) }
    }

    /// Attend qu'un lot arrive : un état, jamais une durée fixe.
    func attendreUnLot() async -> Bool {
        for _ in 0..<400 where lots.isEmpty { try? await Task.sleep(for: .milliseconds(5)) }
        return !lots.isEmpty
    }
}

/// Une résidence qui sert `contrat`, ouverte par un compte dont le refus est `refus`.
private func residence(
    _ hote: String = "demo.test", contrat: String? = VersionContrat.plancher.description, refus: Bool? = false
) -> Installation {
    var installation = Installation(
        adresse: URL(string: "https://\(hote)") ?? ServiceSimule.residence.adresse, nom: "Les Tilleuls",
        aUnLogo: false, versionContrat: contrat)
    installation.profil = ProfilResidence(statut: "locataire", roles: [], refusMesure: refus)
    return installation
}

@MainActor
private func mesure(
    _ service: any ServiceAudience<Installation>, ouverte: Installation?, intervalle: Duration = .seconds(30)
) -> MesureAudience<Installation> {
    let mesure = MesureAudience<Installation>(service: service, intervalle: intervalle, appareil: .ipad)
    mesure.courante = { ouverte }
    return mesure
}

@MainActor
struct MesureAudienceTests {
    @Test func laFilePartDesQuElleAtteintLaBorneDuContrat() async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence())
        for i in 1...LimitesAudience.evenementsParLot { mesure.noter("/tickets/\(i)") }
        #expect(await enregistreur.attendreUnLot())
        let lots = await enregistreur.lots
        #expect(lots.count == 1)
        #expect(lots.first?.pages.count == LimitesAudience.evenementsParLot)
        #expect(lots.first?.appareil == .ipad, "la classe de l'appareil part avec chaque lot (#229)")
        #expect(mesure.file.isEmpty)
    }

    @Test func laFilePartAuBoutDuDelai() async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence(), intervalle: .milliseconds(20))
        mesure.noter("/tableau-de-bord")
        #expect(await enregistreur.attendreUnLot(), "la minuterie a vidé la file")
        #expect(await enregistreur.lots.first?.pages == ["/tableau-de-bord"])
    }

    @Test func viderEnvoieParLotsALaBorne() async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence())
        // Une file plus longue que la borne ne part jamais d'un seul lot (422 en bloc).
        for i in 1..<LimitesAudience.evenementsParLot { mesure.noter("/a/\(i)") }
        await mesure.vider()
        mesure.noter("/b")
        await mesure.vider()
        let tailles = await enregistreur.lots.map(\.pages.count)
        #expect(tailles == [LimitesAudience.evenementsParLot - 1, 1])
        #expect(tailles.allSatisfy { $0 <= LimitesAudience.evenementsParLot })
    }

    @Test(arguments: [true, nil] as [Bool?])
    func unRefusOuUnRefusInconnuNeNoteRien(_ refus: Bool?) async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence(refus: refus))
        mesure.noter("/tickets")
        await mesure.vider()
        #expect(mesure.file.isEmpty)
        #expect(await enregistreur.lots.isEmpty)
    }

    /// Une installation antérieure ignorerait le canal : les vues de l'app y passeraient pour
    /// celles du site. Sous le plancher, ou sans version lisible, rien ne part : la porte de
    /// confidentialité reste fermée sur ce qu'on ne sait pas (#254).
    @Test(arguments: ["1.30.0", "1.27.0", "2.0.0", "illisible", nil] as [String?])
    func uneInstallationAnterieureNeNoteRien(_ contrat: String?) async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence(contrat: contrat))
        mesure.noter("/tickets")
        await mesure.vider()
        #expect(await enregistreur.lots.isEmpty)
    }

    @Test func horsLigneOuSansResidenceRienNeSeNote() async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: nil)
        mesure.noter("/tickets")
        #expect(mesure.file.isEmpty)
    }

    @Test func unePageVideOuTropLongueNeSeMetPasDansLaFile() {
        let mesure = mesure(Enregistreur(), ouverte: residence())
        mesure.noter("")
        mesure.noter("/" + String(repeating: "a", count: LimitesAudience.page))
        let juste = "/" + String(repeating: "a", count: LimitesAudience.page - 1)
        mesure.noter(juste)
        #expect(mesure.file == [juste])
    }

    @Test func leRefusPoseAvantLEnvoiJetteLaFile() async {
        let enregistreur = Enregistreur()
        var ouverte = residence()
        let mesure = MesureAudience<Installation>(service: enregistreur, appareil: .iphone)
        mesure.courante = { ouverte }
        mesure.noter("/tickets")
        ouverte.profil?.refusMesure = true
        await mesure.vider()
        #expect(await enregistreur.lots.isEmpty, "on ne collecte pas ce que le serveur jetterait")
    }

    @Test func changerDeResidenceEnvoieLaFileChezLaResidenceQuittee() async {
        let enregistreur = Enregistreur()
        var ouverte = residence("a.test")
        let mesure = MesureAudience<Installation>(service: enregistreur, appareil: .iphone)
        mesure.courante = { ouverte }
        mesure.noter("/tickets/1")
        ouverte = residence("b.test")
        mesure.noter("/annuaire")
        #expect(await enregistreur.attendreUnLot())
        let lots = await enregistreur.lots
        #expect(lots.map(\.hote) == ["a.test"])
        #expect(lots.first?.pages == ["/tickets/1"])
        #expect(mesure.file == ["/annuaire"], "la note neuve reste pour la résidence ouverte")
    }

    @Test func unEchecNeSeDitPasEtNeSeRejouePas() async {
        let enregistreur = Enregistreur(echoue: true)
        let mesure = mesure(enregistreur, ouverte: residence())
        mesure.noter("/tickets")
        await mesure.vider()
        await mesure.vider()
        #expect(await enregistreur.lots.count == 1)
        #expect(mesure.file.isEmpty)
    }

    @Test func oublierJetteLaFile() async {
        let enregistreur = Enregistreur()
        let mesure = mesure(enregistreur, ouverte: residence())
        mesure.noter("/tickets")
        mesure.oublier()
        await mesure.vider()
        #expect(await enregistreur.lots.isEmpty)
    }
}

// MARK: - Les chemins du site, le corps envoyé

@MainActor
struct CheminsEtCorpsAudienceTests {
    @Test func lesCheminsSontCeuxDuSite() {
        #expect(CheminDuSite.affaire(123) == "/tickets/123")
        #expect(CheminDuSite.sondage(12) == "/sondages/12", "la route générée de la Communauté")
        #expect(CheminDuSite.onglet("telemetry", de: "/admin") == "/admin#telemetry")
        #expect(CheminDuSite.page("tableau-de-bord") == "/tableau-de-bord")
        #expect(CheminDuSite.page("inconnue") == nil)
    }

    /// Une page du site s'adresse par sa route, à un seul endroit (#606) : la FAQ par la route
    /// générée, la politique de confidentialité par celle que déclare `CheminDuSite`.
    @Test func lesAdressesSontComposeesParLaRoute() throws {
        let site = try #require(URL(string: "https://residence.example.com"))
        #expect(CheminDuSite.adresse(page: CheminDuSite.pageFAQ, sur: site).absoluteString
            == "https://residence.example.com/faq")
        #expect(CheminDuSite.adresse(chemin: CheminDuSite.politiqueDeConfidentialite, sur: site).absoluteString
            == "https://residence.example.com/politique-de-confidentialite")
        #expect(
            CheminDuSite.adresse(affaire: 12, sur: site)?.absoluteString == "https://residence.example.com/tickets/12")
        #expect(CheminDuSite.adresse(page: "inconnue", sur: site) == site, "une page absente : la racine")
    }

    @Test func leLotPorteLeCanalDeLAppEtRienDAutre() async throws {
        let serveur = ServeurDeLaMesure()
        let service = ServiceAPI(transport: { _ in serveur })
        try await service.envoyer(["/tickets/12", "/admin#telemetry"], appareil: .ipad, a: ServiceSimule.residence)
        let recue = try #require(serveur.recues.first)
        #expect(recue.operation == "post_telemetry_collect")
        #expect(recue.autorisation == nil, "l'iPhone part avec sa session, jamais un porteur")
        let envoye = try #require(recue.lot)
        #expect(Set(envoye.keys) == ["canal", "appareil", "events"], "la classe de l'appareil, jamais son modèle")
        #expect(envoye["canal"] as? String == "ios")
        #expect(envoye["appareil"] as? String == "ipad")
        let evenements = try #require(envoye["events"] as? [[String: String]])
        #expect(evenements.map { $0["page"] } == ["/tickets/12", "/admin#telemetry"])
        #expect(evenements.allSatisfy { $0["action"] == EnvoiAudience.action })
        #expect(evenements.allSatisfy { Set($0.keys) == ["page", "action"] })
    }

    @Test func lesDeuxServicesRealisentLaMesure() async {
        let _: any ServiceAudience<Installation> = ServiceAPI()
        let simule: any ServiceAudience<Installation> = ServiceSimule(delai: .zero)
        // Le faux serveur refuse comme le vrai un lot hors de ses bornes.
        let tropDePages = Array(repeating: "/a", count: LimitesAudience.evenementsParLot + 1)
        await #expect(throws: ErreurService.self) {
            try await simule.envoyer(tropDePages, appareil: .iphone, a: ServiceSimule.residence)
        }
    }
}

// MARK: - La classe de l'appareil (#229)

struct AppareilAudienceTests {
    /// Chaque fait mène à sa classe, le plus précis d'abord : une app iPhone sur Mac ou sur
    /// Vision Pro n'est ni un iPhone ni un iPad, même si son modèle le dit.
    @Test(arguments: [
        (FaitsAppareil(modele: "iPhone"), AppareilAudience.iphone),
        (FaitsAppareil(modele: "iPad"), .ipad),
        (FaitsAppareil(surMac: true, modele: "iPad"), .mac),
        (FaitsAppareil(surVision: true, modele: "iPad"), .vision),
        (FaitsAppareil(tele: true, modele: "Apple TV"), .appleTv),
        (FaitsAppareil(modele: ""), .iphone),
    ])
    func chaqueAppareilASaClasse(_ faits: FaitsAppareil, _ attendu: AppareilAudience) {
        #expect(AppareilAudience.deduire(faits) == attendu)
    }

    /// Les valeurs envoyées sont celles que le serveur accepte pour le canal `ios`
    /// (`appareilsParCanal`, générées) — et tiennent dans le contrat (`maxLength` 20).
    @Test func lesClassesSontCellesDuServeur() {
        #expect(AppareilAudience.appleTv.rawValue == "apple_tv")
        #expect(AppareilAudience.allCases.allSatisfy { $0.rawValue.count <= 20 })
    }
}
