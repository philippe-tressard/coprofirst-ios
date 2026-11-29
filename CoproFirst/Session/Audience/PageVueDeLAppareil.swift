// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// La page vue d'un appareil à un seul écran — la TV d'un compte, la montre (#456) : notée
    /// à l'ouverture de l'écran et à chaque retour au premier plan, puis envoyée AUSSITÔT. Une
    /// page par ouverture ne remplit jamais la file, et la montre ne reste pas trente secondes
    /// au premier plan : la minuterie de l'iPhone n'y sonnerait presque jamais. La rotation d'un
    /// carrousel n'est pas une page vue.
    func pageVueDeLAppareil<D>(_ chemin: String?, mesure: MesureAudience<D>) -> some View {
        modifier(PageVueDeLAppareil(chemin: chemin, mesure: mesure))
    }
}

private struct PageVueDeLAppareil<D: DestinataireAudience>: ViewModifier {
    let chemin: String?
    let mesure: MesureAudience<D>
    @Environment(\.scenePhase) private var phase
    /// Déjà notée pour ce passage au premier plan ; remis à zéro en arrière-plan.
    @State private var notee = false

    func body(content: Content) -> some View {
        content
            // Au premier plan seulement : la montre se réveille en arrière-plan pour relire la
            // cloche (`DelegueMontre`), et personne ne la regarde alors.
            .onAppear { if phase == .active { noter() } }
            // Une fois par passage au premier plan : la montre repasse par `.inactive` à chaque
            // poignet baissé, sans quitter le premier plan.
            .onChange(of: phase) { _, apres in
                switch apres {
                case .active: noter()
                case .background: notee = false
                default: break
                }
            }
    }

    private func noter() {
        guard !notee, let chemin else { return }
        notee = true
        mesure.noter(chemin)
        Task { await mesure.vider() }
    }
}
