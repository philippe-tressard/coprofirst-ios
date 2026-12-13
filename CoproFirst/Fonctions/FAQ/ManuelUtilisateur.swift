// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le manuel utilisateur dans la langue de l'interface (#554, coprofirst#3339) : son chemin est
/// celui que publie le serveur (`CheminsDuManuel`, généré de `cheminsDuManuel`, #569). Tout serveur
/// au plancher sert les deux langues : l'adresse anglaise n'a plus de porte.
enum ManuelUtilisateur {
    static func adresse(de installation: Installation, langue: Langue = Langue.courante) -> URL {
        installation.adresse.appending(path: CheminsDuManuel.chemin(langue))
    }
}
