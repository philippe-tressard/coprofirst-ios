// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les pages du menu, lues dans la table GÉNÉRÉE (`PagesParDefaut`) : l'iPhone et l'Apple TV.
extension CheminDuSite {
    /// La route d'une page du menu (`pages.ts`) : `communaute` → `/sondages`.
    static func page(_ id: String) -> String? {
        PagesParDefaut.toutes.first { $0.id == id }?.route
    }

    /// Le Fil : `/tableau-de-bord`, sa route générée — celle que note la TV d'un compte (#456).
    static var fil: String? { page(OrdrePages.idFil) }
}
