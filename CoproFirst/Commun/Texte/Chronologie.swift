// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le jour de PARIS, écrit une fois : le Fil (son rangement et ses en-têtes, `ElementDuFil.swift`)
/// et la cloche (#838) le lisent ici. Le fuseau de l'appareil n'y entre jamais.
enum Chronologie {
    /// Le calendrier du fil : le jour de PARIS, celui que le serveur sert (`FluxItem.jour`) et
    /// que `FormatsDuSite` écrit, quel que soit le fuseau de l'appareil (#522). Il suivait
    /// l'appareil : hors de Paris, la semaine du carnet et le jour servi divergeaient.
    static let calendrier: Calendar = {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.locale = Locale(identifier: "fr_FR")
        calendrier.timeZone = FormatsDuSite.paris
        return calendrier
    }()

    /// Combien de jours du calendrier séparent une date de maintenant : 0 aujourd'hui, 1 hier —
    /// jamais un compte d'heures, un jour de changement d'heure en a 23 ou 25. Négatif à venir.
    static func joursDepuis(_ date: Date, maintenant: Date = .now) -> Int {
        calendrier.dateComponents(
            [.day], from: calendrier.startOfDay(for: date), to: calendrier.startOfDay(for: maintenant)
        ).day ?? 0
    }
}
