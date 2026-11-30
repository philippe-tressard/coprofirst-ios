// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La porte de la mesure d'un appareil appairé (#456) : `VersionContrat.mesureParJeton`, GÉNÉRÉE
/// depuis la release qui la sert (v3.132.0, contrat 2.19.0 : `AU_DESSUS_DU_PLANCHER`). En dessous, le serveur ignore
/// le porteur sur la collecte : il rangerait le lot en ANONYME, sans le refus du compte. Défaut
/// FERMÉ : une version absente, illisible ou ancienne n'envoie rien.
enum PorteDeLaMesure {
    /// La TV d'un compte : la résidence admet le jeton sur la collecte. Le refus du profil, que
    /// la TV ne lit pas (`/auth/me` hors de sa portée), le serveur l'applique.
    static func ouverte(_ installation: Installation) -> Bool {
        installation.sert(.mesureParJeton)
    }
}
