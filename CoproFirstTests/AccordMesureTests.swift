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
}
