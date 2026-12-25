// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// `GET /ma-fiche` de l'API simulée (#792) : Camille (11), deux lots — l'un partagé avec une HOMONYME, ce que le
/// serveur peut servir et qu'une clé par le nom perdrait —, un bail donné, un badge et la note qui lui est adressée.
/// Les autres n'ont que leur nom. Tout est inventé.
enum FixturesMaFiche {
    typealias Reponse = ReponseSimulee

    static let camille = #"""
        {
          "compte": {"id": 11, "prenom": "Camille", "nom": "Exemple", "nom_affiche": "Camille EXEMPLE",
            "email": "camille@example.com", "telephone": "01 99 00 00 11", "statut": "copropriétaire_résident",
            "statut_libelle": "Copropriétaire résident", "roles": ["résident"], "roles_libelles": ["Résident"],
            "actif": true, "email_verifie": true, "cree_le": "2026-01-12T09:00:00Z",
            "derniere_connexion": "2026-12-20T17:42:00Z", "batiment_nom": "Bât. A", "etage_libelle": "2ème étage"},
          "lots": [
            {"id": 15, "nom_du_lot": "Logement 21 (lot 15)", "libelle_type_complet": "Appartement – T3",
             "batiment_situation": "Bât. A", "etage_libelle_complet": "2ème étage", "type_lien": "propriétaire",
             "type_lien_libelle": "Copropriétaire résident", "occupants": [{"nom": "Camille EXEMPLE"}],
             "coproprietaires": [{"nom": "Camille EXEMPLE"}, {"nom": "Camille EXEMPLE"}]},
            {"id": 31, "nom_du_lot": "Logement (lot 31)", "libelle_type_complet": "Appartement – T2",
             "batiment_situation": "Bât. A", "etage_libelle_complet": "3ème étage",
             "type_lien_libelle": "Copropriétaire bailleur", "occupants": [{"nom": "Dominique FICTIF"}]}
          ],
          "baux": [
            {"id": 3, "lot_id": 31, "lot_nom": "Logement (lot 31)", "statut": "actif", "statut_libelle": "Actif",
             "date_entree": "2026-03-01", "date_sortie_prevue": "2029-02-28", "bailleur": {"nom": "Camille EXEMPLE"},
             "locataire": {"nom": "Dominique FICTIF"}, "objets": [], "notes": "Bail meublé."}
          ],
          "mandats": [],
          "delegations": [
            {"id": 7, "mandant_nom": "Alix MODÈLE", "aidant_nom": "Camille EXEMPLE", "statut_libelle": "Active",
             "date_debut": "2026-09-01", "date_fin": null}
          ],
          "acces": [
            {"id": 11, "code": "A4F21C07", "type_acces": "vigik", "type_libelle": "Badge Vigik", "statut": "actif",
             "statut_libelle": "Actif", "chez_locataire": false, "lot_id": 15, "lot_libelle": "Logement 21 (lot 15)",
             "porteur_nom": "Camille EXEMPLE", "porteurs": [{"nom": "Camille EXEMPLE"}],
             "perimetre_libelle": "Bât. A", "note_occupant": "Ouvre aussi le local vélos."}
          ],
          "affaires": [
            {"id": 41, "numero": "A-0041", "titre": "Fuite d’eau au plafond du parking", "etat_libelle": "Ouvert",
             "close": false, "lot_nom": "Logement 21 (lot 15)", "auteur": {"nom": "Camille EXEMPLE"},
             "cree_le": "2026-12-02T08:30:00Z", "ferme_le": null}
          ],
          "participation": {"sondages_votes": 0, "idees": 0, "annonces": 0, "sondages": [], "liste_idees": [],
            "liste_annonces": []},
          "commandes": [], "demande_profil_en_attente": false
        }
        """#

    static let parSchema: [Reponse] = [Reponse(nom: "maFiche", schema: "MaFiche", json: camille)]

    static func fiche() throws -> FicheDePersonne {
        FicheDePersonne(try Relecture.generee(Components.Schemas.MaFiche.self, json: camille))
    }
}
#endif
