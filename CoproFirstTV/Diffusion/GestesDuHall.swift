// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

/// Ce que la diffusion du Fil porte, écrit à part :
///
/// - l'écran reste allumé tant qu'il diffuse (`isIdleTimerDisabled`, rendu en quittant) : une
///   Apple TV en veille ne montrerait rien ;
/// - le serveur ne reconnaît plus le jeton (`retiree`) : l'écran revient à l'appairage.
///
/// « Désappairer » et « À propos », qu'un clic sur l'écran proposait, sont dans Réglages depuis
/// que la télécommande navigue (#582, `ReglagesTVView`).
struct GestesDuHall: ViewModifier {
    let retiree: Bool
    let retire: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: retiree) { _, retiree in if retiree { retire() } }
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

extension View {
    func gestesDuHall(retiree: Bool, retire: @escaping () -> Void) -> some View {
        modifier(GestesDuHall(retiree: retiree, retire: retire))
    }
}
