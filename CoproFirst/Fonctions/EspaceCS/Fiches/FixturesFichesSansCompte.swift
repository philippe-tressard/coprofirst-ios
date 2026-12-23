// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// La fiche d'une personne sans compte de l'API simulée (`GET /admin/fiches/sans-compte/{reference}`, #765) :
/// Désirée, que le bail 8 du lot 31 nomme, et que le fichier des lots dit propriétaire de la place 450. Tout est
/// inventé.
enum FixturesFichesSansCompte {
    typealias Reponse = ReponseSimulee

    static let desiree = #"""
        {
          "reference": "bail-8", "nom_affiche": "Désirée MODÈLE",
          "liens_libelles": ["Locataire", "Copropriétaire"], "sources": ["bail", "fichier"],
          "courriels": ["desiree@example.com", "desiree.modele@example.org"], "telephones": ["01 99 00 00 31"],
          "comptes_du_meme_nom": [],
          "avertissement": "Lots réunis par le nom : deux homonymes sans compte partagent cette fiche.",
          "lots": [
            {"id": 31, "numero": "31", "type": "appartement", "nom_du_lot": "Logement (lot 31)",
             "libelle_type_complet": "Appartement – T2", "batiment_nom": "Bât. B",
             "etage_libelle_complet": "3ème étage", "type_lien": "locataire", "type_lien_libelle": "Locataire",
             "occupants": [{"id": 12, "nom": "Dominique FICTIF"}, {"id": null, "nom": "Désirée MODÈLE"}],
             "coproprietaires": [{"id": 13, "nom": "Alix MODÈLE"}]},
            {"id": 450, "numero": "450", "type": "parking", "nom_du_lot": "Place 5 & 6 (lot 450)",
             "libelle_type_complet": "Parking", "batiment_nom": "Bât. B", "etage_libelle_complet": "2ème sous-sol",
             "type_lien": "propriétaire", "type_lien_libelle": "Copropriétaire", "occupants": [],
             "coproprietaires": []}
          ],
          "baux": [
            {"id": 8, "lot_id": 31, "bailleur_id": 13, "locataire_id": null, "locataire_nom": "Modèle",
             "locataire_prenom": "Désirée", "locataire_email": "desiree@example.com",
             "locataire_telephone": "01 99 00 00 31", "date_entree": "2026-03-01", "date_entree_connue": true,
             "date_sortie_prevue": null, "date_sortie_reelle": null, "statut": "actif", "notes": null,
             "cree_le": "2026-03-01T09:00:00Z", "mis_a_jour_le": "2026-03-01T09:00:00Z", "objets": [],
             "locataire_nom_affiche": "Désirée MODÈLE", "locataire_cle": "nom:desiree modele",
             "arrivee_ancienne": true, "lot_nom": "Logement (lot 31)", "statut_libelle": "Actif",
             "bailleur": {"id": 13, "nom": "Alix MODÈLE"}, "locataire": {"id": null, "nom": "Désirée MODÈLE"}}
          ],
          "acces": [], "a_verifier": []
        }
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "ficheSansCompteDesiree", schema: "FicheSansCompte", json: desiree)
    ]

    /// La fiche d'une référence ; `nil` quand elle ne désigne plus personne, comme le serveur (404).
    static func fiche(_ reference: String) throws -> FicheSansCompte? {
        guard reference == "bail-8" else { return nil }
        return FicheSansCompte(try Relecture.generee(Components.Schemas.FicheSansCompte.self, json: desiree))
    }
}
#endif
