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

    /// Les pages qui portent une affaire, un sondage, un document (`pages.ts`) : l'iPhone
    /// (`DroitsAffaires`, `OngletCommunaute`, `OngletsResidence`) et l'Apple TV (le lien d'un
    /// élément du Fil) les lisent ici (#454).
    static let pageAffaires = "mes-demandes"
    static let pageCommunaute = "communaute"
    static let pageResidence = "residence"
    static let pageFAQ = "faq"

    /// La vue Affaires : `/tickets`, la route générée de sa page — jamais écrite à la main (#348).
    static var affaires: String? { page(pageAffaires) }

    /// Une affaire : `/tickets/123` (`routes/(app)/tickets/[id]` du site).
    static func affaire(_ id: Int) -> String? { affaires.map { "\($0)/\(id)" } }

    /// Un sondage : `/sondages/12` (`routes/(app)/sondages/[id]`), sous la route de la Communauté.
    static func sondage(_ id: Int) -> String? { page(pageCommunaute).map { "\($0)/\(id)" } }
}
