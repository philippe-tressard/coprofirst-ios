// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les fiches de personnes de l'API simulée (`GET /admin/fiches/personnes/{compte_id}`, #746, #755) : Camille
/// (11), du conseil, copropriétaire d'un lot PARTAGÉ avec Alix (13) — le badge aussi —, et Dominique (12),
/// locataire d'un lot à DEUX occupants (`occupants`), auteur du dossier 41.
/// Le dossier 41 est celui que sert le détail simulé d'une affaire. Tout est inventé.
enum FixturesFichesPersonne {
    typealias Reponse = ReponseSimulee

    static let camille = #"""
        {
          "compte": {"id": 11, "prenom": "Camille", "nom": "Exemple", "nom_affiche": "Camille EXEMPLE",
            "email": "camille@example.com", "telephone": "01 99 00 00 11", "statut": "copropriétaire_résident",
            "statut_libelle": "Copropriétaire résident", "roles": ["résident", "conseil_syndical"],
            "roles_libelles": ["Résident", "Conseil syndical"], "actif": true, "email_verifie": true,
            "cree_le": "2026-01-12T09:00:00Z", "derniere_connexion": "2026-12-20T17:42:00Z",
            "batiment_nom": "Bât. A", "etage_libelle": "2ème étage"},
          "lots": [
            {"id": 15, "numero": "15", "type": "appartement", "nom_du_lot": "Logement 15",
             "libelle_type_complet": "Appartement – T3", "batiment_nom": "Bât. A",
             "etage_libelle_complet": "2ème étage", "type_lien": "propriétaire",
             "type_lien_libelle": "Copropriétaire résident",
             "occupants": [{"id": 11, "nom": "Camille EXEMPLE"}],
             "coproprietaires": [{"id": 11, "nom": "Camille EXEMPLE"}, {"id": 13, "nom": "Alix MODÈLE"}]}
          ],
          "baux": [], "mandats": [],
          "delegations": [
            {"id": 7, "mandant_id": 13, "mandant_nom": "Alix MODÈLE", "aidant_id": 11,
             "aidant_nom": "Camille EXEMPLE", "statut": "active", "statut_libelle": "Active",
             "motif": "Suivi des courriers", "date_debut": "2026-09-01", "date_fin": null,
             "cree_le": "2026-08-28T09:00:00Z"}
          ],
          "acces": [
            {"id": 11, "code": "A4F21C07", "type_acces": "vigik", "type_libelle": "Badge Vigik", "statut": "actif",
             "statut_libelle": "Actif", "chez_locataire": false, "lot_id": 15, "lot_libelle": "Logement 15",
             "porteur_id": 11, "porteur_nom": "Camille EXEMPLE, Alix MODÈLE", "porteur_rang": 1,
             "porteurs": [{"id": 11, "nom": "Camille EXEMPLE"}, {"id": 13, "nom": "Alix MODÈLE"}],
             "perimetre_libelle": "Bât. A", "exception_cs": true,
             "commentaire": "Ouvre aussi le local vélos.", "cree_le": "2026-02-10T09:00:00Z"}
          ],
          "affaires": [
            {"id": 41, "numero": "A-0041", "titre": "Fuite d’eau au plafond du parking", "statut": "ouvert",
             "etat_libelle": "Ouvert", "close": false, "lot_id": 15, "lot_nom": "Logement 15",
             "auteur_nom": "Dominique FICTIF", "auteur": {"id": 12, "nom": "Dominique FICTIF"},
             "cree_le": "2026-12-02T08:30:00Z", "ferme_le": null}
          ],
          "participation": {"sondages_votes": 1, "idees": 1, "annonces": 0,
            "sondages": [{"id": 1, "titre": "Couleur de la porte du hall", "date": "2026-11-04T18:00:00Z",
                          "lien": "/sondages/1"}],
            "liste_idees": [{"id": 2, "titre": "Un composteur dans la cour", "date": "2026-10-11T18:00:00Z",
                             "lien": "/idees#idee-2"}],
            "liste_annonces": []},
          "commandes": [
            {"id": 5, "type_libelle": "Télécommande", "quantite": 1, "lot_nom": "Logement 15",
             "cree_le": "2026-12-18T10:00:00Z"}
          ],
          "demande_profil_en_attente": false, "a_verifier": []
        }
        """#

    static let dominique = #"""
        {
          "compte": {"id": 12, "prenom": "Dominique", "nom": "Fictif", "nom_affiche": "Dominique FICTIF",
            "email": "dominique@example.com", "statut": "locataire", "statut_libelle": "Locataire",
            "roles": ["résident"], "roles_libelles": ["Résident"], "actif": true, "email_verifie": true,
            "cree_le": "2026-03-02T09:00:00Z", "derniere_connexion": null, "batiment_nom": "Bât. B",
            "etage_libelle": "3ème étage", "nom_proprietaire": "Alix MODÈLE",
            "communaute_exclusion": "probatoire", "communaute_exclu_jusqu_au": "2027-01-31T00:00:00Z"},
          "lots": [
            {"id": 31, "numero": "31", "type": "appartement", "nom_du_lot": "Logement 31",
             "libelle_type_complet": "Appartement – T2", "batiment_nom": "Bât. B",
             "etage_libelle_complet": "3ème étage", "type_lien": "locataire", "type_lien_libelle": "Locataire",
             "occupants": [{"id": 12, "nom": "Dominique FICTIF"},
                           {"id": null, "nom": "Désirée MODÈLE", "source": "bail"}],
             "coproprietaires": [{"id": 13, "nom": "Alix MODÈLE"}]}
          ],
          "baux": [
            {"id": 3, "lot_id": 31, "bailleur_id": 13, "locataire_id": 12, "locataire_nom": "Fictif",
             "locataire_prenom": "Dominique", "locataire_email": "dominique@example.com",
             "locataire_telephone": null, "date_entree": "2026-03-01", "date_entree_connue": false,
             "date_sortie_prevue": "2029-02-28",
             "date_sortie_reelle": null, "statut": "actif", "notes": "Bail meublé.",
             "cree_le": "2026-03-01T09:00:00Z", "mis_a_jour_le": "2026-03-01T09:00:00Z",
             "objets": [{"id": 1, "bail_id": 3, "type": "cle", "libelle": "Clé de la porte palière", "quantite": 2,
                         "reference": null, "statut": "en_possession", "remis_le": "2026-03-01", "rendu_le": null,
                         "notes": null, "cree_le": "2026-03-01T09:00:00Z"}],
             "locataire_nom_affiche": "Dominique FICTIF", "locataire_cle": "compte:12",
             "lot_nom": "Logement 31", "statut_libelle": "Actif",
             "bailleur": {"id": 13, "nom": "Alix MODÈLE"},
             "locataire": {"id": 12, "nom": "Dominique FICTIF", "courriel": "dominique@example.com"}}
          ],
          "mandats": [], "delegations": [], "acces": [], "affaires": [],
          "participation": {"sondages_votes": 0, "idees": 0, "annonces": 0, "sondages": [], "liste_idees": [],
            "liste_annonces": []},
          "commandes": [], "demande_profil_en_attente": true,
          "a_verifier": [
            {"code": "locataire_sans_badge", "gravite": "avertissement",
             "message": "Aucun badge n’est enregistré pour ce locataire.", "lots": ["31"], "objets": []}
          ]
        }
        """#

    /// Personne ne connaît l'entrée du bail de Dominique (contrat 3.41.0, coprofirst#3956, #756).
    static let auDessus = AuDessusDuPlancher(
        schema: "BailFiche", champs: ["date_entree_connue"], contrat: "3.41.0")

    static let parSchema: [Reponse] = [
        Reponse(nom: "ficheCamille", schema: "FichePersonne", json: camille),
        Reponse(nom: "ficheDominique", schema: "FichePersonne", json: dominique),
    ]

    /// La fiche d'un compte ; `nil` pour un compte que les données simulées ne décrivent pas.
    static func fiche(_ compte: Int) throws -> FicheDePersonne? {
        let json = [11: camille, 12: dominique][compte]
        return try json.map {
            FicheDePersonne(
                try Relecture.generee(Components.Schemas.FichePersonne.self, json: $0), corps: Data($0.utf8))
        }
    }
}
#endif
