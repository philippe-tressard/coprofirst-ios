// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les écrans de l'iPhone sur le site (`CheminDuSite`) : lire une affaire dans un chemin, son adresse.
/// Les chemins d'une affaire et d'un sondage, que l'Apple TV compose aussi, sont dans
/// `CheminDuSite+Pages` (#454).
extension CheminDuSite {
    /// L'affaire que désigne un chemin du site (`/tickets/123`, `/tickets/123#msg-4`), `nil` sinon.
    static func affaire(chemin: String) -> Int? {
        guard let affaires, chemin.hasPrefix(affaires + "/") else { return nil }
        return Int(chemin.dropFirst(affaires.count + 1).prefix { $0.isNumber })
    }

    /// L'adresse de la page d'une affaire sur son installation — celle de `lien_ticket()`
    /// côté serveur : le lien qui se copie et se partage.
    static func adresse(affaire id: Int, sur installation: URL) -> URL? {
        affaire(id).map { adresse(chemin: $0, sur: installation) }
    }

    /// L'adresse d'une page du menu sur son installation, par sa route GÉNÉRÉE (`faq` →
    /// `…/faq`) ; la racine de l'installation si la table ne la porte pas (#606).
    static func adresse(page id: String, sur installation: URL) -> URL {
        page(id).map { adresse(chemin: $0, sur: installation) } ?? installation
    }

    /// L'adresse d'un chemin du site (`/politique-de-confidentialite`) sur son installation —
    /// le seul endroit où une route devient une adresse (#606).
    static func adresse(chemin: String, sur installation: URL) -> URL {
        installation.appending(path: String(chemin.drop { $0 == "/" }))
    }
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
