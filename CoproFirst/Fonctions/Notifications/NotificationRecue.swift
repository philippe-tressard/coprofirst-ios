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
    /// Ses pastilles, servies avec elle (`etiquettes`, contrat 4.17.0) ; `nil` : une installation
    /// antérieure, ou une cloche gardée avant (#809). L'iPhone seul les relit.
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

    /// Les deux sections du site : « Aujourd'hui », ce sont les 24 DERNIÈRES HEURES
    /// (`notifications/+page.svelte`, fenêtre glissante), pas le jour du calendrier. La cloche de
    /// l'iPhone et le menu Alertes de l'Apple TV (#582) les lisent ici.
    static func sections(
        _ liste: [NotificationRecue], maintenant: Date = .now
    ) -> (aujourdhui: [NotificationRecue], anciennes: [NotificationRecue]) {
        let seuil = maintenant.addingTimeInterval(-24 * 3600)
        return (liste.filter { $0.creeLe >= seuil }, liste.filter { $0.creeLe < seuil })
    }

    /// Dans les 24 heures, l'heure seule ; au-delà, la date courte — comme le site.
    func quand(maintenant: Date = .now) -> String {
        creeLe > maintenant.addingTimeInterval(-24 * 3600)
            ? FormatsDuSite.heure(creeLe) : FormatsDuSite.dateCourte(creeLe)
    }
}
