// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le drapeau `passkey_a_enregistrer` de GET /auth/me (contrat 3.25.0, coprofirst#3823, #742),
/// servi AU-DESSUS du plancher (`FixturesCompte.auDessus`) : le type généré le jette, il se
/// relit dans le corps servi (`CorpsServi.garder`). Le service réel et l'API simulée passent
/// par ici. Le jour où le plancher le sert, il se lit par le type généré (`ProfilResidence`)
/// et ce relais se retire (`verifier-fixtures.py` le dira).
enum PasskeyAEnregistrer {
    /// Le drapeau du corps servi ; `nil` — corps absent, illisible, ou d'une installation
    /// antérieure — vaut « non » : aucune porte que le serveur n'a pas annoncée.
    static func lu(corps: Data?) -> Bool? {
        Relecture.auDessusDuPlancher(Champs.self, corps: corps)?.passkeyAEnregistrer?.valeur
    }

    /// Le champ, facultatif (`Relecture`, clés en `snake_case`).
    private struct Champs: Decodable, Sendable {
        let passkeyAEnregistrer: Tolere<Bool>?
    }
}
