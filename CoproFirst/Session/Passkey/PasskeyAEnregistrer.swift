// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le drapeau `passkey_a_enregistrer` de GET /auth/me (contrat 3.25.0, coprofirst#3823, #742),
/// lu hors du type généré (`LUS_UN_A_UN`, #727) : il se
/// relit dans le corps servi (`CorpsServi.garder`). Le service réel et l'API simulée passent
/// par ici. Le plancher le sert ; il reste lu ici pour qu'une valeur illisible ne fasse pas
/// échouer la lecture du compte.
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
