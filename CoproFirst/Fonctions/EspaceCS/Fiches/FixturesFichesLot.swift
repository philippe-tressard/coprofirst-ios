// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les fiches de lots de l'API simulée (`GET /admin/fiches/lots/{lot_id}`, #746) : le lot 15, que
/// Camille et Alix partagent, son badge aussi, et le lot 31, loué, dont une occupante n'a pas de compte. Tout est inventé.
enum FixturesFichesLot {
    typealias Reponse = ReponseSimulee

    static let lot15 = #"""
        {
          "lot": {"id": 15, "numero": "15", "type": "appartement", "type_appartement": "T3", "etage": 2,
            "superficie": 64.5, "batiment_id": 1, "batiment_nom": "Bât. A", "nature": "logement",
            "libelle_type": "Appartement", "libelle_type_complet": "Appartement – T3", "libelle_nature": "Logement",
            "nom_du_lot": "Logement 15", "etage_libelle": "2ème", "etage_libelle_complet": "2ème étage",
            "numero_usage": "21", "perimetres": [], "alertes": [],
            "quotes_parts": [{"cle": "generales", "libelle": "Charges générales", "numerateur": 120,
                              "denominateur": 10000}]},
          "personnes": [
            {"id": 11, "nom": "Camille EXEMPLE", "lien": "propriétaire", "lien_libelle": "Copropriétaire résident",
             "courriel": "camille@example.com", "telephone": "01 99 00 00 11",
             "autres_lots": ["Local à vélos (lot 417)"]},
            {"id": 13, "nom": "Alix MODÈLE", "lien": "propriétaire", "lien_libelle": "Copropriétaire bailleur",
             "courriel": "alix@example.com", "autres_lots": ["Logement 31"]}
          ],
          "baux": [], "mandats": [],
          "acces": [
            {"id": 11, "code": "A4F21C07", "type_acces": "vigik", "type_libelle": "Badge Vigik", "statut": "actif",
             "statut_libelle": "Actif", "chez_locataire": false, "lot_id": 15, "lot_libelle": "Logement 15",
             "porteur_id": 11, "porteur_nom": "Camille EXEMPLE, Alix MODÈLE", "porteur_rang": 1,
             "porteurs": [{"id": 11, "nom": "Camille EXEMPLE"}, {"id": 13, "nom": "Alix MODÈLE"}],
             "perimetre_libelle": "Bât. A", "cree_le": "2026-02-10T09:00:00Z"}
          ],
          "affaires": [],
          "documents": [{"id": 9, "titre": "Diagnostic du logement", "publie_le": "2026-05-04T09:00:00Z"}],
          "a_verifier": []
        }
        """#

    static let lot31 = #"""
        {
          "lot": {"id": 31, "numero": "31", "type": "appartement", "type_appartement": "T2", "etage": 3,
            "superficie": 41.0, "batiment_id": 2, "batiment_nom": "Bât. B", "nature": "logement",
            "libelle_type": "Appartement", "libelle_type_complet": "Appartement – T2", "libelle_nature": "Logement",
            "nom_du_lot": "Logement 31", "etage_libelle": "3ème", "etage_libelle_complet": "3ème étage",
            "nom_courant": null, "designation_reglement": "Appartement avec loggia", "perimetres": [], "alertes": []},
          "personnes": [
            {"id": 13, "nom": "Alix MODÈLE", "lien": "bailleur", "lien_libelle": "Copropriétaire bailleur",
             "courriel": "alix@example.com", "autres_lots": []},
            {"id": 12, "nom": "Dominique FICTIF", "lien": "locataire", "lien_libelle": "Locataire",
             "courriel": "dominique@example.com", "autres_lots": []},
            {"id": null, "nom": "Désirée MODÈLE", "lien": "locataire", "lien_libelle": "Locataire",
             "telephone": "01 99 00 00 31", "source": "bail", "autres_lots": []}
          ],
          "baux": [],
          "mandats": [
            {"id": 2, "lot_id": 31, "lot_nom": "Logement 31", "type_mandat": "gestion", "date_debut": "2026-01-01",
             "date_fin": null, "actif": true,
             "mandataire": {"id": null, "nom": "Agence de la Gare", "courriel": "agence@example.com",
                            "source": "fichier"},
             "bailleur": {"id": 13, "nom": "Alix MODÈLE"}}
          ],
          "acces": [
            {"id": 14, "code": "A4F21C31", "type_acces": "vigik", "type_libelle": "Badge Vigik", "statut": "perdu",
             "statut_libelle": "Perdu", "chez_locataire": true, "locataire_nom": "Dominique FICTIF", "lot_id": 31,
             "lot_libelle": "Logement 31", "porteur_id": 13, "porteur_nom": "Alix MODÈLE", "porteur_rang": 2,
             "porteurs": [{"id": 13, "nom": "Alix MODÈLE"}], "perimetre_libelle": "Bât. B",
             "cree_le": "2025-09-01T10:00:00Z"}
          ],
          "affaires": [], "documents": [],
          "a_verifier": [
            {"code": "locataire_sans_badge", "gravite": "avertissement",
             "message": "Aucun badge n’est enregistré pour ce locataire.", "lots": ["31"], "objets": []}
          ]
        }
        """#

    /// Le locataire chez qui est le badge du lot 31 (contrat 3.41.0, coprofirst#3957, #758).
    static let auDessus = AuDessusDuPlancher(
        schema: "AccesFiche", champs: ["locataire_nom"], contrat: "3.41.0")

    static let parSchema: [Reponse] = [
        Reponse(nom: "ficheLot15", schema: "FicheLot", json: lot15),
        Reponse(nom: "ficheLot31", schema: "FicheLot", json: lot31),
    ]

    /// La fiche d'un lot ; `nil` pour un lot que les données simulées ne décrivent pas.
    static func fiche(_ lot: Int) throws -> FicheDeLot? {
        let json = [15: lot15, 31: lot31][lot]
        return try json.map {
            FicheDeLot(try Relecture.generee(Components.Schemas.FicheLot.self, json: $0), corps: Data($0.utf8))
        }
    }
}
#endif
