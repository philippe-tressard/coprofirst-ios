// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les deux locataires d'un lot et les locataires successifs de l'installation simulée, à la forme de leurs routes
/// (contrat 4.42.0). Toutes les personnes sont inventées.
enum FixturesLocatairesDUnLot {
    typealias Reponse = ReponseSimulee

    /// Un remplacement probable, un compte à valider, et un même foyer déjà confirmé.
    static let seconds = #"""
        [{"ancien": {"ref": "compte:21", "nom_affiche": "Dominique EXEMPLE", "arrive_le": "2023-09-01",
                     "inscrit_le": "2023-09-04", "a_valider": false, "lots": ["Logement 12 (lot 12)"]},
          "nouveau": {"ref": "compte:22", "nom_affiche": "Sacha EXEMPLE", "arrive_le": null,
                      "inscrit_le": "2027-01-03", "a_valider": false, "lots": ["Logement 12 (lot 12)"]},
          "hypothese": "remplacement", "lots": ["Logement 12 (lot 12)"], "proprietaire": "Alix MODÈLE",
          "rattache": true, "a_decider": true, "decide_le": null, "decide_par": null},
         {"ancien": {"ref": "bail:7", "nom_affiche": "Camille EXEMPLE", "arrive_le": "2025-03-01",
                     "inscrit_le": null, "a_valider": false, "lots": ["Logement 24 (lot 24)"]},
          "nouveau": {"ref": "compte:23", "nom_affiche": "Claude MODÈLE", "arrive_le": null,
                      "inscrit_le": "2027-01-06", "a_valider": true, "lots": []},
          "hypothese": "a_confirmer", "lots": ["Logement 24 (lot 24)"], "proprietaire": null,
          "rattache": false, "a_decider": true, "decide_le": null, "decide_par": null},
         {"ancien": {"ref": "compte:24", "nom_affiche": "Alex EXEMPLE", "arrive_le": "2024-05-01",
                     "inscrit_le": "2024-05-02", "a_valider": false, "lots": ["Logement 33 (lot 33)"]},
          "nouveau": {"ref": "compte:25", "nom_affiche": "Elsa EXEMPLE", "arrive_le": null,
                      "inscrit_le": "2026-02-10", "a_valider": false, "lots": []},
          "hypothese": "meme_foyer", "lots": ["Logement 33 (lot 33)"], "proprietaire": null,
          "rattache": true, "a_decider": false, "decide_le": "2026-02-12T10:00:00Z", "decide_par": "Basile DURAND"}]
        """#

    static let successifs = #"""
        [{"lot_id": 12, "lot_nom": "Logement 12 (lot 12)", "locataires": [
            {"nom_affiche": "Sacha EXEMPLE", "depuis": "2027-01-03", "jusqu_au": null, "en_place": true},
            {"nom_affiche": "Dominique EXEMPLE", "depuis": "2023-09-01", "jusqu_au": "2026-12-31", "en_place": false}]},
         {"lot_id": 26, "lot_nom": "Cave (lot 26)", "locataires": [
            {"nom_affiche": "Camille EXEMPLE", "depuis": null, "jusqu_au": "2025-02-28", "en_place": false}]}]
        """#
    static let parSchema: [Reponse] = [
        Reponse(nom: "secondsLocataires", schema: "SecondLocataireLu", json: seconds),
        Reponse(nom: "locatairesSuccessifs", schema: "LocatairesDuLot", json: successifs),
    ]

    static func secondsLus() throws -> [SecondLocataire] {
        try Relecture.generee([Components.Schemas.SecondLocataireLu].self, json: seconds).map(SecondLocataire.init)
    }

    static func successifsLus() throws -> [LocatairesSuccessifsDUnLot] {
        try Relecture.generee([Components.Schemas.LocatairesDuLot].self, json: successifs)
            .map(LocatairesSuccessifsDUnLot.init)
    }
}

/// Comme le serveur : un cas disparu ou changé refuse, avec sa phrase ; chaque geste rend la liste.
extension ServiceSimule: ServiceLocatairesDUnLot {
    func secondsLocataires(_ installation: Installation) async throws -> [SecondLocataire] {
        try await Task.sleep(for: .milliseconds(200))
        return try modifierSimule(depuis: FixturesLocatairesDUnLot.secondsLus) { $0 }
    }

    func memeFoyer(_ cas: SecondLocataire, dans installation: Installation) async throws -> [SecondLocataire] {
        try await Task.sleep(for: .milliseconds(300))
        return try modifierSimule(depuis: FixturesLocatairesDUnLot.secondsLus) { liste in
            guard let rang = liste.firstIndex(where: { $0.id == cas.id && $0.aDecider }) else {
                throw ErreurService.refus(.init(phrase: "Cette situation a changé depuis : relisez la liste"))
            }
            liste[rang].aDecider = false
            liste[rang].decideLe = .now
            return liste
        }
    }

    func depart(
        de parti: LocataireDUnLot, le jour: Date, _ cas: SecondLocataire, dans installation: Installation
    ) async throws -> [SecondLocataire] {
        try await Task.sleep(for: .milliseconds(300))
        return try modifierSimule(depuis: FixturesLocatairesDUnLot.secondsLus) { liste in
            guard liste.contains(where: { $0.id == cas.id }), cas.partisPossibles.contains(parti) else {
                throw ErreurService.refus(.init(phrase: "Cette situation a changé depuis : relisez la liste"))
            }
            liste.removeAll { $0.id == cas.id }
            return liste
        }
    }

    func locatairesSuccessifs(_ installation: Installation) async throws -> [LocatairesSuccessifsDUnLot] {
        try await Task.sleep(for: .milliseconds(200))
        return try FixturesLocatairesDUnLot.successifsLus()
    }
}
#endif
