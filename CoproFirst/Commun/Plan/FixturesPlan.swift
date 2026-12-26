// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI

#if DEBUG
/// `GET /plan/mes-niveaux` de l'API simulée (#747) : le logement du compte simulé à son étage, sa place dans un
/// sous-sol commun — sur la portion de son bâtiment, dans une pièce qui réunit plusieurs lots. Le local à vélos
/// n'est pas dessiné. Géométries et numéros inventés.
enum FixturesPlan {
    typealias Reponse = ReponseSimulee

    static let mesNiveaux = #"""
        [
          {"id": 3, "batiment_id": 1, "batiment": "Bât. A", "etage": 2, "libelle": "2ème étage", "lots": [15],
           "cadre": [0, 0, 24, 16], "contours": [[[1, 1], [23, 1], [23, 15], [1, 15]]],
           "orientations": {"haut": "Rue", "bas": "Jardin"},
           "legende": [{"teinte": "mon_lot", "libelle": "Mon lot"}, {"teinte": "autre_lot", "libelle": "Autre lot"},
             {"teinte": "escalier", "libelle": "Escalier"}],
           "entrees": [{"depuis": [12, 18], "vers": [12, 15], "libelle": "Entrée", "a_ce_niveau": false}],
           "signes": [{"nature": "extincteur", "point": [13, 9], "libelle": "Extincteur"}],
           "legende_signes": [{"nature": "extincteur", "libelle": "Extincteur"}],
           "zones": [
             {"id": 31, "teinte": "mon_lot", "libelle": "21", "centre": [6, 5],
              "points": [[1, 1], [11, 1], [11, 9], [1, 9]], "seuils": [[[8, 9], [9, 9]]],
              "lots": [{"id": 15, "nom_du_lot": "Logement 21 (lot 15)", "numero": "21", "nature": "logement"}]},
             {"id": 32, "teinte": "autre_lot", "libelle": "", "centre": [18, 5],
              "points": [[13, 1], [23, 1], [23, 9], [13, 9]], "seuils": [], "lots": []},
             {"id": 33, "teinte": "escalier", "libelle": "ESC", "centre": [12, 5],
              "points": [[11, 1], [13, 1], [13, 9], [11, 9]], "seuils": [], "lots": []}
           ]},
          {"id": 1, "batiment": "Résidence", "etage": -2, "libelle": "Sous-sol 2", "lots": [450],
           "cadre": [0, 0, 80, 30], "contours": [], "orientations": {},
           "legende": [{"teinte": "mon_lot", "libelle": "Mon lot"}],
           "signes": [{"nature": "sortie_parking", "point": [45, 24], "angle": 180, "texte": "Sortie",
               "libelle": "Sortie du parking"},
             {"nature": "sortie_parking", "point": [75, 24], "angle": 90, "libelle": "Sortie du parking"},
             {"nature": "bac_sable", "point": [55, 24], "libelle": "Bac à sable"},
             {"nature": "extincteur", "point": [55.5, 24], "libelle": "Extincteur"},
             {"nature": "bacs_tri", "point": [65, 24], "libelle": "Bacs de tri"}],
           "legende_signes": [{"nature": "sortie_parking", "libelle": "Sortie du parking"},
             {"nature": "bac_sable", "libelle": "Bac à sable"}],
           "portions": [{"batiment_id": 2, "batiment": "Bât. B", "cadre": [40, 0, 40, 30], "lots": [450]}],
           "zones": [
             {"id": 11, "teinte": "mon_lot", "libelle": "5 & 6", "centre": [60, 10],
              "points": [[50, 5], [70, 5], [70, 15], [50, 15]], "seuils": [], "partagee": true,
              "lots": [{"id": 450, "nom_du_lot": "Place 5 & 6 (lot 450)", "numero": "5 & 6", "nature": "parking"}]}
           ]}
        ]
        """#

    static let parSchema: [Reponse] = [Reponse(nom: "mesNiveaux", schema: "NiveauDeMesLots", json: mesNiveaux)]

    static func etages() throws -> [EtagePlan] {
        try Relecture.generee([Components.Schemas.NiveauDeMesLots].self, json: mesNiveaux).compactMap(EtagePlan.init)
    }
}
#endif
