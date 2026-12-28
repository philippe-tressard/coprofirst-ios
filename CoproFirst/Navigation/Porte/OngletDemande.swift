// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Une page qui tient elle-même son onglet prend celui que la porte lui demande (#809 : l'alerte
    /// d'un contrat, d'une idée), sous-onglet compris (#872) ; `CadreAOnglets` le fait pour les siennes
    /// (#750). Un onglet que le compte n'ouvre pas laisse celui de la page : c'est elle qui en juge.
    func ongletDemande(_ page: String, prendre: @escaping (OngletVise) -> Void) -> some View {
        modifier(OngletDemande(page: page, prendre: prendre))
    }
}

private struct OngletDemande: ViewModifier {
    let page: String
    let prendre: (OngletVise) -> Void
    @Environment(Parcours.self) private var parcours

    private var demande: OngletVise? {
        parcours.porte.ongletVise.flatMap { $0.page == page ? $0 : nil }
    }

    func body(content: Content) -> some View {
        content.onChange(of: demande, initial: true) { _, demande in
            guard let demande else { return }
            prendre(demande)
            parcours.porte.ongletVise = nil
        }
    }
}
