// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Le compte que l'API simulée sert par GET /auth/me quand la passkey est à enregistrer
/// (#742) : en JSON, à la forme de la route, jugé contre le contrat par
/// `scripts/verifier-fixtures.py`, et relu par le MÊME branchement que le service réel
/// (`ProfilResidence.init(_:)`).
///
/// Tout est inventé : aucun nom de personne réelle.
enum FixturesCompte {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /auth/me → `UserRead` : un administrateur inscrit depuis v4.17.0, sans passkey.
    static let sansPasskey = #"""
        {"id": 11, "prenom": "Camille", "nom": "Exemple", "email": "camille.exemple@example.com", "actif": true,
         "nom_affiche": "Camille EXEMPLE", "nom_aide_affiche": "", "est_moderateur": true,
         "role": "admin", "statut": "copropriétaire_résident", "cree_le": "2026-12-17T08:00:00Z",
         "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
         "passkey_a_enregistrer": true}
        """#

    /// Le même, sa passkey enregistrée sur le site : le drapeau est tombé.
    static let avecPasskey = #"""
        {"id": 11, "prenom": "Camille", "nom": "Exemple", "email": "camille.exemple@example.com", "actif": true,
         "nom_affiche": "Camille EXEMPLE", "nom_aide_affiche": "", "est_moderateur": true,
         "role": "admin", "statut": "copropriétaire_résident", "cree_le": "2026-12-17T08:00:00Z",
         "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
         "passkey_a_enregistrer": false, "regle_autres_batiments_mail": true}
        """#

    /// Un compte qui n'a pas répondu à la question de la mesure d'audience : le serveur sert aussi « refus » (#858).
    static let mesureSansReponse = #"""
        {"id": 11, "prenom": "Camille", "nom": "Exemple", "email": "camille.exemple@example.com", "actif": true,
         "nom_affiche": "Camille EXEMPLE", "nom_aide_affiche": "", "est_moderateur": true,
         "role": "admin", "statut": "copropriétaire_résident", "cree_le": "2026-12-17T08:00:00Z",
         "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
         "opt_out_telemetrie": true, "telemetrie_a_demander": true}
        """#

    /// Le même, d'une installation 4.63.0 à sa première visite : sans réponse, et rien à montrer (coprofirst#4255).
    static let questionPasEncore = #"""
        {"id": 11, "prenom": "Camille", "nom": "Exemple", "email": "camille.exemple@example.com", "actif": true,
         "nom_affiche": "Camille EXEMPLE", "nom_aide_affiche": "", "est_moderateur": true,
         "role": "admin", "statut": "copropriétaire_résident", "cree_le": "2026-12-17T08:00:00Z",
         "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
         "opt_out_telemetrie": true, "telemetrie_a_demander": true,
         "telemetrie_question_a_poser": false}
        """#

    /// D'une installation 4.65.0 : « Non » dit à l'ancien texte, rien n'est compté, la question revient
    /// (coprofirst#4287).
    static let mesureReposee = #"""
        {"id": 11, "prenom": "Camille", "nom": "Exemple", "email": "camille.exemple@example.com", "actif": true,
         "nom_affiche": "Camille EXEMPLE", "nom_aide_affiche": "", "est_moderateur": true,
         "role": "admin", "statut": "copropriétaire_résident", "cree_le": "2026-12-17T08:00:00Z",
         "onboarding_complete": true, "onboarding_etape": 4, "preferences_notifications": "{}",
         "opt_out_telemetrie": true, "telemetrie_a_demander": false, "telemetrie_question_a_poser": false,
         "telemetrie_muette": true, "telemetrie_question_reposee": true}
        """#

    /// Le compte relu par le type GÉNÉRÉ, comme le service réel.
    static func lu(_ json: String) -> ProfilResidence? {
        (try? Relecture.generee(Components.Schemas.UserRead.self, json: json))
            .map { ProfilResidence($0, corps: Data(json.utf8)) }
    }

    /// Au-dessus du plancher : la case courriel « Des autres bâtiments » agit-elle pour ce compte (#831) ?
    static let auDessus = AuDessusDuPlancher(
        schema: "UserRead", champs: ["regle_autres_batiments_mail"], contrat: "4.21.0")

    /// Au-dessus du plancher : la question de la mesure d'audience (coprofirst#4226, #858).
    static let auDessusMesure = AuDessusDuPlancher(
        schema: "UserRead", champs: ["telemetrie_a_demander"], contrat: "4.32.0")

    /// Au-dessus du plancher : le moment de la question (coprofirst#4255, #858).
    static let auDessusMoment = AuDessusDuPlancher(
        schema: "UserRead", champs: ["telemetrie_question_a_poser"], contrat: "4.37.0")

    /// Au-dessus du plancher : le « Non » compté sans nom et la question reposée (coprofirst#4287, #871).
    static let auDessusAnonyme = AuDessusDuPlancher(
        schema: "UserRead", champs: ["telemetrie_muette", "telemetrie_question_reposee"], contrat: "4.38.0")

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "sansPasskey", schema: "UserRead", json: sansPasskey),
        Reponse(nom: "avecPasskey", schema: "UserRead", json: avecPasskey),
        Reponse(nom: "mesureSansReponse", schema: "UserRead", json: mesureSansReponse),
        Reponse(nom: "questionPasEncore", schema: "UserRead", json: questionPasEncore),
        Reponse(nom: "mesureReposee", schema: "UserRead", json: mesureReposee),
    ]
}
#endif
