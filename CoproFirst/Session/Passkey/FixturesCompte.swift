// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Le compte que l'API simulée sert par GET /auth/me quand la passkey est à enregistrer
/// (#742) : en JSON, à la forme de la route, jugé contre le contrat par
/// `scripts/verifier-fixtures.py`, et relu par le MÊME branchement que le service réel
/// (`PasskeyAEnregistrer.lu`).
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
         "passkey_a_enregistrer": false}
        """#

    /// La passkey à enregistrer : servie au-dessus du plancher (contrat 3.25.0, release v4.17.0
    /// — coprofirst#3823). Relue dans le corps de GET /auth/me (`PasskeyAEnregistrer`).
    static let auDessus = AuDessusDuPlancher(
        schema: "UserRead", champs: ["passkey_a_enregistrer"], contrat: "3.25.0")

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "sansPasskey", schema: "UserRead", json: sansPasskey),
        Reponse(nom: "avecPasskey", schema: "UserRead", json: avecPasskey),
    ]
}
#endif
