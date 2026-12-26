// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

#if DEBUG
/// Le plan vu du conseil : les lots 15 et 450 sont dessinés, le 31 n'est que dans la coupe.
enum FixturesPlanLots {
    typealias Reponse = ReponseSimulee

    static let schemaCoupe = #"""
        {"batiments": [
           {"id": 1, "libelle": "Bât. A", "niveaux": [
              {"etage": 3, "libelle": "3ème étage", "lots": [
                 {"id": 31, "numero": "31", "nature": "appartement", "libelle_nature": "Appartement",
                  "nom_du_lot": "Logement (lot 31)"}]},
              {"etage": 2, "libelle": "2ème étage", "lots": [
                 {"id": 15, "numero": "15", "numero_usage": "21", "nature": "appartement",
                  "libelle_nature": "Appartement", "nom_du_lot": "Logement 21 (lot 15)"}]}]}],
         "sous_sols": [
           {"etage": -2, "libelle": "Sous-sol 2", "photos": ["/uploads/sous-sol.jpg"], "circulations": [
              {"code": "asc-b", "libelle": "Ascenseur B", "lots": [
                 {"id": 450, "numero": "450", "numero_usage": "5 & 6", "nature": "parking",
                  "libelle_nature": "Parking", "nom_du_lot": "Parking 5 & 6 (lot 450)",
                  "photos": ["/uploads/place.jpg"]}]}]}],
         "non_situes": [
           {"id": 90, "numero": "90", "nature": "cave", "libelle_nature": "Cave", "nom_du_lot": "Cave (lot 90)"}]}
        """#

    static let niveaux = #"""
        [{"id": 3, "batiment_id": 1, "batiment": "Bât. A", "etage": 2, "libelle": "2ème étage", "lots": [15]},
         {"id": 1, "batiment": "Résidence", "etage": -2, "libelle": "Sous-sol 2", "lots": [450]}]
        """#

    static let niveauEtage = #"""
        {"id": 3, "batiment_id": 1, "batiment": "Bât. A", "etage": 2, "libelle": "2ème étage", "lots": [15],
         "cadre": [0, 0, 24, 16], "cadre_atelier": [0, 0, 24, 16],
         "contours": [[[1, 1], [23, 1], [23, 15], [1, 15]]], "orientations": {"haut": "Rue"}, "revision": 1,
         "legende": [{"teinte": "autre_lot", "libelle": "Lot"}],
         "zones": [{"id": 31, "nature": "lot", "teinte": "autre_lot", "libelle": "21", "centre": [2.5, 2],
           "points": [[1, 1], [4, 1], [4, 3], [1, 3]], "seuils": [], "portes": [],
           "lots": [{"id": 15, "nom_du_lot": "Logement 21 (lot 15)", "numero": "21", "nature": "logement"}]}]}
        """#

    static let niveauSousSol = #"""
        {"id": 1, "batiment": "Résidence", "etage": -2, "libelle": "Sous-sol 2", "lots": [450],
         "cadre": [0, 0, 80, 30], "cadre_atelier": [0, 0, 80, 30], "contours": [], "orientations": {},
         "revision": 1, "legende": [{"teinte": "autre_lot", "libelle": "Lot"}],
         "zones": [{"id": 11, "nature": "lot", "teinte": "autre_lot", "libelle": "5 & 6", "centre": [40, 15],
           "points": [[20, 8], [60, 8], [60, 22], [20, 22]], "seuils": [], "portes": [],
           "lots": [{"id": 450, "nom_du_lot": "Parking 5 & 6 (lot 450)", "numero": "5 & 6", "nature": "parking"}]}]}
        """#

    static let planResidence = #"""
        {"situe": true, "largeur": 60, "hauteur": 40, "source": "Cadastre et BD TOPO (IGN)",
         "parcelles": [[[2, 2], [58, 2], [58, 38], [2, 38]]],
         "contours": [{"id": 1, "batiment_id": 1, "libelle": "Bât. A", "reference": "A", "rang": 1,
           "notable": true, "surface": 384, "centre": [18, 16],
           "points": [[6, 8], [30, 8], [30, 24], [6, 24]]}],
         "batiments": [{"id": 1, "libelle": "Bât. A"}]}
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "schemaCoupe", schema: "SchemaCoupe", json: schemaCoupe),
        Reponse(nom: "niveaux", schema: "NiveauResume", json: niveaux),
        Reponse(nom: "niveauEtage", schema: "NiveauPlan", json: niveauEtage),
        Reponse(nom: "niveauSousSol", schema: "NiveauPlan", json: niveauSousSol),
        Reponse(nom: "planResidence", schema: "PlanResidence", json: planResidence),
    ]

    static func schema() throws -> SchemaDeCoupe {
        try SchemaDeCoupe(Relecture.generee(Components.Schemas.SchemaCoupe.self, json: schemaCoupe))
    }

    static func resumes() throws -> [NiveauResume] {
        try Relecture.generee([Components.Schemas.NiveauResume].self, json: niveaux).map(NiveauResume.init)
    }

    static func niveau(_ id: Int) throws -> EtagePlan? {
        let json: String? = id == 3 ? niveauEtage : id == 1 ? niveauSousSol : nil
        return try json.flatMap {
            try EtagePlan(.init(Relecture.generee(Components.Schemas.NiveauPlan.self, json: $0)))
        }
    }

    static func residence() throws -> PlanDeResidence? {
        try PlanDeResidence(Relecture.generee(Components.Schemas.PlanResidence.self, json: planResidence))
    }
}
#endif
