// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension VersionContrat {
    /// Au-dessus du plancher : POST /telemetry/collect admet le jeton d'appareil (TV d'un compte,
    /// montre) et rattache leur lot au compte, refus du profil compris (coprofirst#3195, inventaire
    /// `jeton_appareil` de coprofirst#3196) — contrat 2.19.0. Aucune route ne s'ajoute : la porte
    /// dit un comportement servi, d'où sa déclaration ici, hors de `AU_DESSUS_DU_PLANCHER`.
    static let mesureParJeton = VersionContrat(2, 19, 0)
}

/// La porte de la mesure d'un appareil appairé (#456). En dessous de 2.19.0, le serveur ignore
/// le porteur sur la collecte : il rangerait le lot en ANONYME, sans le refus du compte. Défaut
/// FERMÉ : une version absente, illisible ou ancienne n'envoie rien.
enum PorteDeLaMesure {
    /// La TV d'un compte : la résidence admet le jeton sur la collecte. Le refus du profil, que
    /// la TV ne lit pas (`/auth/me` hors de sa portée), le serveur l'applique.
    static func ouverte(_ installation: Installation) -> Bool {
        installation.sert(.mesureParJeton)
    }
}
