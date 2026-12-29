// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Les champs que le client généré TAIT (`LUS_UN_A_UN`, scripts/generateurs/contrat.py) : ils se lisent un à
// un dans le corps servi. D'une forme que le contrat ne prévoit pas, aucun ne fait échouer la réponse qui le
// porte (#727). Une entrée retirée de la table rend ce test rouge.

/// Un objet JSON de `json` (une liste), ses champs `champs` remplacés par une forme que le contrat ne prévoit pas.
private func abime(_ json: String, _ champs: [String]) throws -> String {
    let liste = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])
    let abimee = liste.map { objet in
        var objet = objet
        for champ in champs { objet[champ] = ["illisible": [1]] }
        return objet
    }
    return try #require(String(bytes: try JSONSerialization.data(withJSONObject: abimee), encoding: .utf8))
}

private func seLit<T: Decodable>(_ type: T.Type, _ json: String, _ champs: [String]) throws {
    let liste = try Relecture.generee([T].self, json: try abime(json, champs))
    #expect(!liste.isEmpty)
}

@Suite struct ChampsLusUnAUnTests {
    @Test func unDossierSeLitMalgreUnChampIllisible() throws {
        try seLit(
            Components.Schemas.TicketRead.self, FixturesDetailAffaire.affaires,
            ["nombre_suites", "a_la_main", "prestataires_en_main"])
    }

    @Test func unBailSeLitMalgreUnChampIllisible() throws {
        try seLit(Components.Schemas.BailOut.self, FixturesAcces.baux, ["locataire_cle", "date_entree_connue"])
        try seLit(
            Components.Schemas.BailArrivantOut.self, FixturesArrivants.sansBailleur,
            [
                "locataire_cle", "acces_par_le_conseil", "bienvenue_publiee", "date_entree_connue",
                "arrivee_ancienne",
            ])
    }

    @Test func unAccesSeLitMalgreUnChampIllisible() throws {
        try seLit(
            Components.Schemas.AccesPorteur.self, FixturesAcces.mesVigiks,
            ["personne_exterieure", "peut_confier", "note_occupant", "modifie_le"])
        try seLit(
            Components.Schemas.AccesAdminOut.self, FixturesBadgesCS.vigiks,
            ["personne_exterieure", "peut_confier", "locataire_nom"])
    }

    @Test func uneAlerteSeLitMalgreDesPastillesIllisibles() throws {
        let json = #"""
            [{"id": 1, "type": "info", "titre": "Titre", "corps": "Texte", "lue": false, "urgente": false,
              "cree_le": "2026-12-26T10:00:00"}]
            """#
        try seLit(Components.Schemas.NotificationRead.self, json, ["etiquettes"])
    }

    @Test func unCompteEtLeReglementSeLisentMalgreUnChampIllisible() throws {
        try seLit(Components.Schemas.EtatReglement.self, "[\(FixturesReglement.etat)]", ["avertissement_question"])
        try seLit(
            Components.Schemas.UserRead.self, "[\(FixturesCompte.mesureSansReponse)]",
            ["regle_autres_batiments_mail", "telemetrie_a_demander"])
    }
}
