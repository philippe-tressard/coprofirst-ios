// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Une alerte reçue, telle que GET /notifications la sert (`NotificationRead`).
struct NotificationRecue: Hashable, Sendable, Identifiable, Codable {
    let id: Int
    let type: String
    let titre: String
    /// Du HTML de l'éditeur : il passe par `TexteDuSite`.
    let corps: String
    var lue: Bool
    let urgente: Bool
    let creeLe: Date
    /// Le chemin du site de ce dont elle parle (`/tickets/34`), servi ; `nil` sans page. Seul
    /// l'iPhone l'ouvre (`Destination.deLAlerte`, #809).
    var lien: String?
    /// Ses pastilles, servies avec elle (`etiquettes`) ; `nil` : illisibles, ou une cloche gardée
    /// avant (#809). L'iPhone seul les relit.
    var etiquettes: [Etiquette]?

    /// Une pastille servie : son texte, dans la langue du lecteur, et la classe `badge-*` du site.
    struct Etiquette: Hashable, Sendable, Codable {
        let texte: String
        let teinte: String
    }
}

extension NotificationRecue {
    init(lue notification: Components.Schemas.NotificationRead) {
        self.init(
            id: notification.id, type: notification._type, titre: notification.titre, corps: notification.corps,
            lue: notification.lue, urgente: notification.urgente, creeLe: notification.creeLe,
            lien: notification.lien)
    }

    /// Les trois sections de la cloche, au jour de PARIS comme le Fil (#838, coprofirst#4173) ;
    /// une date un peu en avance sur l'appareil reste d'aujourd'hui. La cloche de l'iPhone et le
    /// menu Alertes de l'Apple TV (#582) les lisent ici.
    static func sections(_ liste: [NotificationRecue], maintenant: Date = .now) -> SectionsDeCloche {
        let ages = liste.map { (alerte: $0, age: Chronologie.joursDepuis($0.creeLe, maintenant: maintenant)) }
        return SectionsDeCloche(
            aujourdhui: ages.filter { $0.age <= 0 }.map(\.alerte),
            hier: ages.filter { $0.age == 1 }.map(\.alerte),
            anciennes: ages.filter { $0.age > 1 }.map(\.alerte))
    }

    /// Aujourd'hui et hier, l'heure seule ; avant, la date courte.
    func quand(maintenant: Date = .now) -> String {
        Chronologie.joursDepuis(creeLe, maintenant: maintenant) <= 1
            ? FormatsDuSite.heure(creeLe) : FormatsDuSite.dateCourte(creeLe)
    }
}

/// La cloche rangée par jour ; une section vide ne s'affiche pas.
struct SectionsDeCloche {
    let aujourdhui: [NotificationRecue]
    let hier: [NotificationRecue]
    let anciennes: [NotificationRecue]
}
