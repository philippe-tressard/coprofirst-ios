// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les comptes que l'API simulée sert à « Utilisateurs » — en JSON, à la forme de leur
/// route, lus par les types GÉNÉRÉS puis par le MÊME branchement que le service réel, et
/// jugés contre le contrat par `scripts/verifier-fixtures.py`.
///
/// Tout est inventé : aucun nom de personne réelle.
enum FixturesUtilisateursAdmin {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /admin/utilisateurs → `[UtilisateurAdminRead]`, à la forme du serveur v3.89.0 :
    /// le nom affiché, « Prénom NOM » (#135), et les gestes de rôle d'un administrateur qui lit la liste — Camille est le
    /// seul administrateur, son rôle Admin ne se retire pas ; un compte inactif n'a aucun
    /// geste ; Sacha, le compte technique de l'opérateur, n'en a aucun non plus : son rôle
    /// ne se retire pas d'ici (une instance commune, `-instance-commune`, #94).
    static let utilisateurs = #"""
        [
          {"id": 11, "prenom": "Camille", "nom": "Exemple", "nom_affiche": "Camille EXEMPLE",
           "nom_aide_affiche": "", "est_moderateur": true, "email": "camille.exemple@example.com",
           "statut": "copropriétaire_résident", "role": "propriétaire", "roles": ["propriétaire",
           "conseil_syndical", "admin"],
           "actif": true, "email_verifie": true, "batiment_nom": "Bâtiment A", "has_lots": true, "has_tc": true,
           "has_vigik": true, "has_bail": false, "etiquettes": {"loti": "ok", "tc": "ok", "vigik": "ok",
           "bail": "sans_objet"},
           "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
           "communaute_banni": false,
           "gestes_roles": {"conseil_syndical": "retirer", "admin": null, "operateur": "ajouter",
           "sous_preuve": ["admin", "operateur"]},
           "derniere_connexion": "2026-11-09T18:20:00Z", "cree_le": "2025-03-02T10:00:00Z"},
          {"id": 12, "prenom": "Dominique", "nom": "Fictif", "nom_affiche": "Dominique FICTIF",
           "ancien_nom": "Dominique EXEMPLE",
           "nom_aide_affiche": "", "est_moderateur": false, "email": "dominique@example.com",
           "statut": "locataire", "role": "résident", "roles": ["résident"], "nom_proprietaire": "Sacha Exemple",
           "actif": true, "email_verifie": true, "batiment_nom": "Bâtiment B", "has_lots": true, "has_tc": false,
           "has_vigik": true, "has_bail": true, "etiquettes": {"loti": "ok", "tc": "manque", "vigik": "ok",
           "bail": "ok"},
           "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
           "communaute_ban_jusqu_au": "2026-12-05T10:00:00Z", "communaute_ban_count": 1, "communaute_banni": true,
           "gestes_roles": {"conseil_syndical": null, "admin": null, "operateur": null,
           "sous_preuve": ["admin", "operateur"]},
           "derniere_connexion": "2026-11-02T08:00:00Z", "cree_le": "2025-09-14T10:00:00Z"},
          {"id": 13, "prenom": "Alix", "nom": "Modèle", "nom_affiche": "Alix MODÈLE",
           "nom_aide_affiche": "", "est_moderateur": false, "email": "alix@example.com",
           "statut": "copropriétaire_bailleur", "role": "propriétaire", "roles": ["propriétaire"],
           "actif": true, "email_verifie": true, "batiment_nom": null, "has_lots": false, "has_tc": false,
           "has_vigik": false, "has_bail": false, "etiquettes": {"loti": "manque", "tc": "sans_objet",
           "vigik": "sans_objet", "bail": "manque"},
           "onboarding_complete": false, "onboarding_etape": 2, "preferences_notifications": "{}",
           "communaute_banni": false,
           "gestes_roles": {"conseil_syndical": "ajouter", "admin": "ajouter", "operateur": null,
           "sous_preuve": ["admin", "operateur"]},
           "purge_avertie_le": "2026-10-28T06:00:00Z", "derniere_connexion": null, "cree_le": "2026-04-30T10:00:00Z"},
          {"id": 14, "prenom": "Morgan", "nom": "Fictif", "nom_affiche": "Morgan FICTIF",
           "nom_aide_affiche": "", "est_moderateur": false, "email": "morgan@example.com",
           "statut": "copropriétaire_résident", "role": "propriétaire", "roles": ["propriétaire", "résident"],
           "actif": false, "email_verifie": false, "batiment_nom": "Bâtiment A", "has_lots": false, "has_tc": false,
           "has_vigik": false, "has_bail": false, "etiquettes": {"loti": "manque", "tc": "manque",
           "vigik": "manque", "bail": "sans_objet"},
           "onboarding_complete": false, "onboarding_etape": 0, "preferences_notifications": "{}",
           "communaute_banni": false,
           "gestes_roles": {"conseil_syndical": null, "admin": null, "operateur": null,
           "sous_preuve": ["admin", "operateur"]},
           "derniere_connexion": null, "cree_le": "2026-11-08T21:00:00Z"},
          {"id": 15, "prenom": "Sacha", "nom": "Plateforme", "nom_affiche": "Sacha PLATEFORME",
           "nom_aide_affiche": "", "est_moderateur": false, "email": "operateur@example.com",
           "statut": "admin_technique", "role": "externe", "roles": ["operateur"],
           "actif": true, "email_verifie": true, "batiment_nom": null, "has_lots": false, "has_tc": false,
           "has_vigik": false, "has_bail": false, "etiquettes": {"loti": "manque", "tc": "sans_objet",
           "vigik": "sans_objet", "bail": "sans_objet"},
           "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
           "communaute_banni": false,
           "gestes_roles": {"conseil_syndical": null, "admin": null, "operateur": null,
           "sous_preuve": ["admin", "operateur"]},
           "derniere_connexion": "2026-11-10T07:30:00Z", "cree_le": "2025-01-15T10:00:00Z"}
        ]
        """#

    /// POST /admin/utilisateurs/{id}/auto-match → `AutoMatchRelance` : l'annonce du serveur.
    static let rapprochement = #"""
        {"ok": true, "auto_match": {"lots": 0},
         "annonce": {"ton": "warning", "texte": "Aucun lot trouvé dans l'import pour ce compte."}}
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "utilisateurs", schema: "UtilisateurAdminRead", json: utilisateurs),
        Reponse(nom: "rapprochement", schema: "AutoMatchRelance", json: rapprochement),
    ]

    /// Au-dessus du plancher : un nom changé à confirmer, et les rôles qu'on ne donne qu'avec
    /// son mot de passe (coprofirst#4264, #859).
    static let nomChange = AuDessusDuPlancher(
        schema: "UtilisateurAdminRead", champs: ["ancien_nom"], contrat: "4.34.0")
    static let sousPreuve = AuDessusDuPlancher(schema: "GestesRoles", champs: ["sous_preuve"], contrat: "4.34.0")

    static func lus() throws -> [UtilisateurAdmin] {
        let generes = try Relecture.generee([Components.Schemas.UtilisateurAdminRead].self, json: utilisateurs)
        return UtilisateurAdmin.lus(generes, corps: Data(utilisateurs.utf8))
    }

    static func annonceDuRapprochement() throws -> PhraseAvis {
        PhraseAvis(try Relecture.generee(Components.Schemas.AutoMatchRelance.self, json: rapprochement).annonce)
    }
}
#endif
