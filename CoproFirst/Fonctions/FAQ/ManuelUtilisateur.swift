// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le manuel utilisateur, un document par langue (#554, coprofirst#3339) : aux mêmes ancres,
/// à l'adresse de chaque langue (`CHEMINS_DU_MANUEL` du serveur, `manuel.ts` du site — ni l'un
/// ni l'autre n'est publié, d'où cette table, la seule de l'app).
enum ManuelUtilisateur {
    /// Le chemin du manuel de `langue`. Un `switch` sans `default` : une langue ajoutée à
    /// l'app ne compile pas sans son manuel.
    static func chemin(_ langue: Langue) -> String {
        switch langue {
        case .fr: "manuel-utilisateur.html"
        case .en: "manuel-utilisateur.en.html"
        }
    }

    /// Le manuel que l'installation sert dans `langue` : sa propre langue si elle la sert
    /// (`VersionContrat.manuelAnglais`), sinon le français — l'adresse anglaise d'un serveur
    /// plus ancien rendrait une page introuvable.
    static func adresse(de installation: Installation, langue: Langue = Langue.courante) -> URL {
        let servie = langue == .en && !installation.sert(.manuelAnglais) ? Langue.fr : langue
        return installation.adresse.appending(path: chemin(servie))
    }
}
