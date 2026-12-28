// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La barre d'onglets d'une page du site, en pastilles qui défilent : un onglet par
/// pastille, `onglet.<id>` pour les tests. Les onglets viennent d'`OngletsDuSite.ouverts`
/// (jamais une liste écrite dans l'écran) — Mes lots & accès, Prestataires, Espace CS.
/// Quand sa largeur change (la colonne de fiche de l'iPad qui s'ouvre), l'onglet ouvert revient à
/// l'écran : la barre rétrécie gardait sa position, et il restait caché au-delà du bord (#746).
/// De même quand un lien ou une alerte ouvre un onglet hors du bord (#872) ; déjà visible, rien ne bouge.
struct BarreOnglets: View {
    let onglets: [OngletDuSite]
    @Binding var actif: String

    var body: some View {
        ScrollViewReader { lecteur in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(onglets, id: \.id) { onglet in
                        Pastille(libelle: onglet.libelle, retenue: onglet.id == actif) {
                            withAnimation(.snappy(duration: 0.22)) { actif = onglet.id }
                        }
                        .accessibilityIdentifier("onglet.\(onglet.id)")
                    }
                }
                .padding(.vertical, 4)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in
                lecteur.scrollTo(actif, anchor: .center)
            }
            .onChange(of: onglets.map(\.id) + [actif]) { lecteur.scrollTo(actif) }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: actif)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Onglets")
    }
}
