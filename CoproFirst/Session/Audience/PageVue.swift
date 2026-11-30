// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les écrans de l'iPhone sur le site (`CheminDuSite`) : ses affaires, ses sondages.
extension CheminDuSite {
    /// La vue Affaires : `/tickets`, la route générée de sa page (`DroitsAffaires.page`) —
    /// jamais écrite à la main (#348).
    static var affaires: String? { page(DroitsAffaires.page) }

    /// Une affaire : `/tickets/123` (`routes/(app)/tickets/[id]` du site).
    static func affaire(_ id: Int) -> String? { affaires.map { "\($0)/\(id)" } }

    /// L'affaire que désigne un chemin du site (`/tickets/123`, `/tickets/123#msg-4`), `nil` sinon.
    static func affaire(chemin: String) -> Int? {
        guard let affaires, chemin.hasPrefix(affaires + "/") else { return nil }
        return Int(chemin.dropFirst(affaires.count + 1).prefix { $0.isNumber })
    }

    /// L'adresse de la page d'une affaire sur son installation — celle de `lien_ticket()`
    /// côté serveur : le lien qui se copie et se partage.
    static func adresse(affaire id: Int, sur installation: URL) -> URL? {
        affaire(id).map { installation.appending(path: String($0.dropFirst())) }
    }

    /// Un sondage : `/sondages/12` (`routes/(app)/sondages/[id]`), sous la route de la Communauté.
    static func sondage(_ id: Int) -> String? { page(OngletCommunaute.page).map { "\($0)/\(id)" } }
}

extension View {
    /// Note l'écran comme une page vue du site — à son apparition, et à chaque changement
    /// de chemin (un autre onglet). `nil` : rien à noter.
    func pageVue(_ chemin: String?) -> some View { modifier(PageVue(chemin: chemin)) }
}

private struct PageVue: ViewModifier {
    let chemin: String?
    @Environment(Parcours.self) private var parcours

    func body(content: Content) -> some View {
        content
            .onAppear { if let chemin { parcours.audience.noter(chemin) } }
            .onChange(of: chemin) { _, neuf in
                if let neuf { parcours.audience.noter(neuf) }
            }
    }
}
