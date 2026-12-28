// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// La mesure d'audience ne se rattache au compte qu'avec son accord (coprofirst#4226, #858).

@MainActor
private func parcoursOuvert(
    contrat: VersionContrat = .plancher, question: Bool? = nil
) throws -> (Parcours, ServiceSimule) {
    let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
    let service = ServiceSimule(delai: .milliseconds(1))
    service.profilSimule.mesureADemander = true
    service.profilSimule.questionMesureAPoser = question
    let parcours = Parcours(
        service: service, connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    var residence = ServiceSimule.residence
    residence.versionContrat = contrat.description
    parcours.ouvrir(residence, premiereConnexion: true)
    // Face ID écarté : sa feuille passe avant la question (essai d'interface de la première connexion).
    parcours.proposerFaceID = false
    return (parcours, service)
}

@MainActor
struct AccordMesureTests {
    @Test func sansReponseLEnvoiContinueMalgreLeRefusServi() throws {
        let profil = try #require(FixturesCompte.lu(FixturesCompte.mesureSansReponse))
        #expect(profil.mesureADemander == true)
        #expect(profil.refusMesure == false, "seul un « Non » coupe l'envoi")
    }

    @Test func uneResidenceQuiNePosePasLaQuestionNEnMontreAucune() throws {
        let profil = try #require(FixturesCompte.lu(FixturesCompte.sansPasskey))
        #expect(profil.mesureADemander == nil)
        #expect(profil.refusMesure == false)
    }

    @Test func unePageVueAvantLAccordNePartPasApres() async throws {
        let (parcours, _) = try parcoursOuvert()
        await parcours.rafraichirProfil()
        parcours.audience.noter("/annuaire")
        #expect(parcours.audience.file == ["/annuaire"], "sans réponse, la page se note")
        try await parcours.repondreMesure(true, dans: ServiceSimule.residence)
        #expect(parcours.audience.file.isEmpty, "elle porterait le compte : elle se jette")
        #expect(parcours.ouverteAJour?.profil?.mesureADemander == false)
        parcours.audience.noter("/tickets")
        #expect(parcours.audience.file == ["/tickets"])
    }

    @Test func unRefusCoupeLEnvoi() async throws {
        let (parcours, _) = try parcoursOuvert()
        await parcours.rafraichirProfil()
        try await parcours.repondreMesure(false, dans: ServiceSimule.residence)
        parcours.audience.noter("/tickets")
        #expect(parcours.audience.file.isEmpty)
    }

    /// L'alerte urgente touchée d'abord : l'app va à son sujet, la question attend.
    @Test func uneAlerteToucheeEcarteLaQuestionJusquALOuvertureSuivante() async throws {
        let (parcours, _) = try parcoursOuvert()
        await parcours.rafraichirProfil()
        #expect(parcours.mesureAPoser(ServiceSimule.residence), "ouverture ordinaire : elle se pose")
        parcours.suivreDeDehors(
            Destination(adresse: ServiceSimule.residence.adresse, ecran: .affaire(id: 41, message: nil)),
            decouvrir: false)
        #expect(parcours.mesureAPoser(ServiceSimule.residence) == false)
    }

    @Test func uneValeurGardeeNePoseRienAvantLaLectureDuCompte() async throws {
        let (parcours, service) = try parcoursOuvert()
        let garde = try await service.profil(ServiceSimule.residence)
        parcours.connues.noter(garde, pour: ServiceSimule.residence)
        #expect(parcours.ouverteAJour?.profil?.mesureADemander == true, "la valeur est bien là")
        #expect(parcours.mesureAPoser(ServiceSimule.residence) == false)
        await parcours.rafraichirProfil()
        #expect(parcours.mesureAPoser(ServiceSimule.residence))
    }

    /// Hors ligne puis réseau revenu, dans la même session : rien avant la relecture.
    @Test func chaqueOuvertureRelitLeCompteEtRepartANeuf() async throws {
        let (parcours, _) = try parcoursOuvert()
        await parcours.rafraichirProfil()
        parcours.mesureFermee = ServiceSimule.residence.adresse
        parcours.ouvrir(ServiceSimule.residence, consultation: ConsultationHorsLigne(aJourAu: .now))
        await parcours.rafraichirProfil()
        parcours.consultation = nil
        #expect(parcours.mesureAPoser(ServiceSimule.residence) == false, "lu avant la coupure : ne compte plus")
        await parcours.rafraichirProfil()
        #expect(parcours.mesureAPoser(ServiceSimule.residence), "relu en ligne, et fermée d'avant oubliée")
    }

    /// Le lien reçu avant l'ouverture (démarrage à froid) : la question reste écartée à l'arrivée.
    @Test func unLienEnAttenteGardeLaQuestionEcartee() async throws {
        let (parcours, _) = try parcoursOuvert()
        parcours.changer(pour: nil)
        parcours.suivreDeDehors(
            Destination(adresse: ServiceSimule.residence.adresse, ecran: .affaire(id: 41, message: nil)))
        parcours.ouvrir(ServiceSimule.residence)
        await parcours.rafraichirProfil()
        #expect(parcours.ouverteAJour?.profil?.mesureADemander == true)
        #expect(parcours.mesureAPoser(ServiceSimule.residence) == false)
    }
}

/// Le moment de la question et sa fermeture, tels que la résidence les dit (coprofirst#4255, contrat 4.37.0).
@MainActor
struct MomentDeLaQuestionTests {
    private let adresse = ServiceSimule.residence.adresse

    /// La résidence ouverte, son compte lu, d'une installation qui sert la fermeture.
    private func lu(question: Bool? = true, contrat: VersionContrat = .questionMesure) async throws -> ResidenceLue {
        let (parcours, service) = try parcoursOuvert(contrat: contrat, question: question)
        await parcours.rafraichirProfil()
        return ResidenceLue(parcours: parcours, service: service, residence: try #require(parcours.ouverte))
    }

    private struct ResidenceLue {
        let parcours: Parcours
        let service: ServiceSimule
        let residence: Installation
    }

    @Test func leChampServiSeLitDuCorps() throws {
        let profil = try #require(FixturesCompte.lu(FixturesCompte.questionPasEncore))
        #expect(profil.questionMesureAPoser == false)
        #expect(profil.mesureADemander == true)
        #expect(try #require(FixturesCompte.lu(FixturesCompte.mesureSansReponse)).questionMesureAPoser == nil)
    }

    @Test func leServeurDitQuandLaPoser() async throws {
        let premiere = try await lu(question: false)
        let (pasEncore, residence) = (premiere.parcours, premiere.residence)
        #expect(pasEncore.mesureAPoser(residence) == false, "sans réponse, mais pas à cette ouverture")
        let seconde = try await lu(question: true)
        let (due, autre) = (seconde.parcours, seconde.residence)
        #expect(due.mesureAPoser(autre))
    }

    @Test func fermeeSansReponseElleNePartQuUneFois() async throws {
        let lue = try await lu()
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        await parcours.fermerQuestionMesure(residence)?.value
        #expect(service.fermeturesDeQuestion == 1)
        #expect(parcours.fermerQuestionMesure(residence) == nil, "le geste et la feuille qui part : un envoi")
        #expect(parcours.ouverteAJour?.profil?.mesureADemander == true, "fermer n'est pas répondre")
        parcours.audience.noter("/tickets")
        #expect(parcours.audience.file == ["/tickets"])
    }

    @Test func unEchecNeSeDitPasEtElleReviendra() async throws {
        let lue = try await lu()
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        service.fermetureRefusee = true
        await parcours.fermerQuestionMesure(residence)?.value
        #expect(parcours.mesureAPoser(residence) == false, "fermée pour cette ouverture")
        parcours.ouvrir(residence)
        await parcours.rafraichirProfil()
        #expect(parcours.mesureAPoser(residence))
    }

    /// La relecture manque : la réponse notée suffit à ne plus la poser.
    @Test func repondueElleNeSEnvoiePasCommeFermee() async throws {
        let lue = try await lu()
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        service.horsLigneSimule = true
        try await parcours.repondreMesure(true, dans: residence)
        #expect(parcours.ouverteAJour?.profil?.questionMesureAPoser == false)
        #expect(parcours.fermerQuestionMesure(residence) == nil)
        #expect(service.fermeturesDeQuestion == 0)
    }

    @Test func fermeePendantLEnvoiDUneReponseRienDePlusNePart() async throws {
        let lue = try await lu()
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        let reponse = Task { try await parcours.repondreMesure(true, dans: residence) }
        while !parcours.audience.suspendue { await Task.yield() }
        #expect(parcours.fermerQuestionMesure(residence) == nil)
        #expect(parcours.mesureFermee == adresse, "la fenêtre se ferme quand même")
        try await reponse.value
        #expect(service.fermeturesDeQuestion == 0)
    }

    /// Écartée par une alerte n'est pas fermée : le serveur la reposera.
    @Test func ecarteeParUneAlerteRienNePart() async throws {
        let lue = try await lu()
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        parcours.suivreDeDehors(
            Destination(adresse: adresse, ecran: .affaire(id: 41, message: nil)), decouvrir: false)
        #expect(parcours.fermerQuestionMesure(residence) == nil)
        #expect(service.fermeturesDeQuestion == 0)
        parcours.ouvrir(residence)
        await parcours.rafraichirProfil()
        #expect(parcours.mesureAPoser(residence))
    }

    @Test func uneResidenceSansLaRouteNeRecoitRien() async throws {
        let lue = try await lu(question: nil, contrat: .plancher)
        let parcours = lue.parcours
        let service = lue.service
        let residence = lue.residence
        #expect(parcours.mesureAPoser(residence), "serveur ancien : la règle de la réponse absente")
        #expect(parcours.fermerQuestionMesure(residence) == nil)
        #expect(parcours.mesureAPoser(residence) == false)
        #expect(service.fermeturesDeQuestion == 0)
    }

    @Test func laFermetureVaASaRoute() async throws {
        let serveur = RouteGardee()
        try? await ServiceAPI(transport: { _ in serveur }).fermerQuestionMesure(ServiceSimule.residence)
        #expect(serveur.demandes == ["POST /auth/question-mesure/fermer"])
    }
}

/// « Non, anonyme » et « Plus tard » (coprofirst#4287, contrat 4.38.0, #871).
@MainActor
struct MesureAnonymeTests {
    /// La résidence 4.38.0 ouverte, son compte lu ; `muette` : un « Non » donné à l'ancien texte.
    private func ouverte(muette: Bool = false) async throws -> (Parcours, ServiceSimule) {
        let (parcours, service) = try parcoursOuvert(contrat: .questionPlusTard, question: !muette)
        service.profilSimule.mesureMuette = muette
        service.profilSimule.questionMesureReposee = muette
        if muette {
            (service.profilSimule.refusMesure, service.profilSimule.mesureADemander) = (true, false)
        }
        await parcours.rafraichirProfil()
        return (parcours, service)
    }

    @Test func lesChampsServisSeLisentDuCorps() throws {
        let profil = try #require(FixturesCompte.lu(FixturesCompte.mesureReposee))
        #expect(profil.mesureMuette == true)
        #expect(profil.questionMesureReposee == true)
        #expect(profil.mesureCoupee == true)
        #expect(try #require(FixturesCompte.lu(FixturesCompte.questionPasEncore)).mesureMuette == nil)
    }

    @Test func unNonAnonymeLaisseLesPagesPartir() async throws {
        let (parcours, _) = try await ouverte()
        try await parcours.repondreMesure(false, dans: ServiceSimule.residence)
        #expect(parcours.ouverteAJour?.profil?.refusMesure == true)
        parcours.audience.noter("/tickets")
        #expect(parcours.audience.file == ["/tickets"], "le serveur la compte sans le compte")
    }

    @Test func unAncienNonCoupeJusquALaNouvelleReponse() async throws {
        let (parcours, _) = try await ouverte(muette: true)
        parcours.audience.noter("/tickets")
        #expect(parcours.audience.file.isEmpty)
        #expect(parcours.mesureAPoser(ServiceSimule.residence), "reposée, même sans `question_a_poser`")
        try await parcours.repondreMesure(false, dans: ServiceSimule.residence)
        #expect(parcours.ouverteAJour?.profil?.questionMesureReposee == false)
        parcours.audience.noter("/annuaire")
        #expect(parcours.audience.file == ["/annuaire"])
    }

    @Test func plusTardNEstNiFermerNiRepondre() async throws {
        let (parcours, service) = try await ouverte()
        let residence = try #require(parcours.ouverte)
        await parcours.reporterQuestionMesure(residence)?.value
        #expect(service.reportsDeQuestion == 1)
        #expect(parcours.fermerQuestionMesure(residence) == nil, "la feuille qui part n'ajoute rien")
        #expect(service.fermeturesDeQuestion == 0)
        #expect(parcours.ouverteAJour?.profil?.mesureADemander == true)
    }

    @Test func anonymeNePartQuAvecLeTexteQuiLAnnonce() async throws {
        let serveur = RouteGardee()
        let service = ServiceAPI(transport: { _ in serveur })
        try? await service.refuserTelemetrie(true, anonyme: true, dans: ServiceSimule.residence)
        try? await service.refuserTelemetrie(true, anonyme: false, dans: ServiceSimule.residence)
        try? await service.reporterQuestionMesure(ServiceSimule.residence)
        #expect(serveur.corps.prefix(2) == [
            #"{"anonyme":true,"opt_out_telemetrie":true}"#, #"{"opt_out_telemetrie":true}"#,
        ])
        #expect(serveur.demandes.last == "POST /auth/question-mesure/plus-tard")
    }
}

private final class RouteGardee: ClientTransport, @unchecked Sendable {
    var demandes: [String] = []
    var corps: [String] = []
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        demandes.append("\(request.method.rawValue) \(request.path ?? "")")
        if let body { corps.append(try await String(collecting: body, upTo: 1024)) }
        return (HTTPResponse(status: .noContent), nil)
    }
}
