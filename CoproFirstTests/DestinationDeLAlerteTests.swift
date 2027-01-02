// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Ce qu'ouvre une alerte de la cloche (#809) : les formes que sert `utils/liens.py` de coprofirst.

private let residence = ServiceSimule.residence

private func alerte(_ lien: String?) -> NotificationRecue {
    NotificationRecue(
        id: 1, type: "ticket", titre: "Alerte", corps: "", lue: false, urgente: false, creeLe: .now, lien: lien)
}

@Test(arguments: [
    ("/tickets/34", Destination.Ecran.affaire(id: 34, message: nil)),
    ("/tickets/34#msg-45", .affaire(id: 34, message: 45)),
    ("/annuaire", .page("annuaire")),
    ("/faq#faq-7", .page("faq")),
    ("/sondages", .page("communaute", onglet: "sondages")),
    ("/sondages/12", .page("communaute", onglet: "sondages")),
    ("/annonces#annonce-12", .page("communaute", onglet: "annonces")),
    ("/idees#idee-4", .page("communaute", onglet: "idees")),
    ("/profil", .page("profil")),
    ("/prestataires#presta-23", .page("prestataires")),
    ("/prestataires/contrats#contrat-4", .page("prestataires", onglet: "contrats")),
    // Un document, un rapport de la Fiche (#936) ; une autre ancre n'ouvre que la page.
    ("/residence#doc-5", .page("residence", onglet: "fiche", sous: "doc-5")),
    ("/residence#diag-3", .page("residence", onglet: "fiche", sous: "diag-3")),
    ("/residence#doc-", .page("residence")),
    ("/residence#plans", .page("residence")),
    ("/residence/reglement#question-reglement-3", .page("residence", onglet: "reglement")),
    // Un lot rendu : l'onglet, et ses Archives où le motif se lit (#872).
    ("/mon-lot/location", .page("mon-lot", onglet: "location")),
    ("/mon-lot/location/archives", .page("mon-lot", onglet: "location", sous: "archives")),
    ("/espace-cs/baux/archives", .page("espace-cs", onglet: "baux", sous: "archives")),
    ("/espace-cs/baux/inconnu", .page("espace-cs", onglet: "baux")),
    ("/espace-cs/reporting", .page("espace-cs", onglet: "reporting")),
    ("/espace-cs/courriels", .page("espace-cs", onglet: "courriels")),
    ("/admin?onglet=a_traiter", .page("admin")),
])
func lAlerteOuvreCeDontElleParle(lien: String, ecran: Destination.Ecran) {
    let attendue = Destination(adresse: residence.adresse, ecran: ecran)
    #expect(Destination.deLAlerte(alerte(lien), dans: residence) == attendue)
}

@Test(arguments: [
    nil, "", "/", "/consignes", "/auth/connexion",
    // Un lien servi ne fait jamais sortir de la résidence.
    "//ailleurs.example.com/tickets/3", "https://ailleurs.example.com/tickets/3",
    "http://tilleuls.example.com/tickets/3",
    "javascript:alert(1)",
])
func cetteAlerteNOuvreRien(lien: String?) {
    #expect(Destination.deLAlerte(alerte(lien), dans: residence) == nil)
}

@MainActor
@Test func lEcranDeLAlerteSuitLaFeuilleRefermeeEtUneSeuleFois() throws {
    let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
    let parcours = Parcours(
        service: ServiceSimule(delai: .zero),
        connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    parcours.ouvrir(residence)
    parcours.clocheOuverte = true
    parcours.porte.apresLaCloche = Destination.deLAlerte(alerte("/annuaire"), dans: residence)
    #expect(parcours.onglet != "annuaire" && parcours.ouverteDansPlus != "annuaire", "rien tant que la cloche est là")
    parcours.suivreLAlerteTouchee()
    #expect(parcours.onglet == "annuaire" || parcours.ouverteDansPlus == "annuaire")
    #expect(!parcours.clocheOuverte && parcours.porte.apresLaCloche == nil)
    parcours.onglet = OrdrePages.idFil
    parcours.suivreLAlerteTouchee()
    #expect(parcours.onglet == OrdrePages.idFil, "la cloche refermée par OK n'ouvre rien")
}

/// Une cloche gardée par la montre avant #809 n'a pas de `lien` : elle se relit.
@Test func uneAlerteGardeeSansLienSeRelit() throws {
    let garde = Data(
        #"{"id":3,"type":"ticket","titre":"T","corps":"","lue":false,"urgente":false,"creeLe":0}"#.utf8)
    #expect(try JSONDecoder().decode(NotificationRecue.self, from: garde).lien == nil)
}
