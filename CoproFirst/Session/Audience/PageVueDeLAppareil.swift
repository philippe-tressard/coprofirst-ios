// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// La page vue d'un appareil sans menu — la TV d'un compte, la montre (#456) : notée à chaque
    /// apparition au premier plan (un retour du détail compris, comme le site) et à chaque retour
    /// depuis l'arrière-plan, puis envoyée AUSSITÔT. Une page par visite ne remplit jamais la
    /// file, et la montre ne reste pas trente secondes au premier plan : la minuterie de l'iPhone
    /// n'y sonnerait presque jamais. La rotation d'un carrousel n'est pas une page vue.
    func pageVueDeLAppareil<D>(_ chemin: String?, mesure: MesureAudience<D>) -> some View {
        modifier(PageVueDeLAppareil(chemin: chemin, mesure: mesure))
    }
}

private struct PageVueDeLAppareil<D: DestinataireAudience>: ViewModifier {
    let chemin: String?
    let mesure: MesureAudience<D>
    @Environment(\.scenePhase) private var phase
    /// Apparue hors du premier plan (au lancement, au réveil d'arrière-plan de la montre) : la
    /// vue se compte quand quelqu'un la regarde, au passage à `.active`.
    @State private var enAttente = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                if phase == .active { noter() } else { enAttente = true }
            }
            // Le poignet baissé passe par `.inactive` sans quitter le premier plan : il ne recompte
            // pas. Le retour depuis l'arrière-plan, si.
            .onChange(of: phase) { avant, apres in
                guard apres == .active, enAttente || avant == .background else { return }
                enAttente = false
                noter()
            }
    }

    private func noter() {
        guard let chemin else { return }
        mesure.noter(chemin)
        Task { await mesure.vider() }
    }
}
