// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// La mesure d'audience ne se rattache au compte qu'avec son accord (coprofirst#4226, #858).

@MainActor
private func parcoursOuvert() throws -> (Parcours, ServiceSimule) {
    let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
    let service = ServiceSimule(delai: .milliseconds(1))
    service.profilSimule.mesureADemander = true
    let parcours = Parcours(
        service: service, connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    var residence = ServiceSimule.residence
    residence.versionContrat = VersionContrat.plancher.description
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
