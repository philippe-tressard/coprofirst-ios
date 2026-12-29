// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// La barre d'une feuille qui y porte ses boutons (« Annuler », « Enregistrer », « Fermer ») : elle
    /// reste en place quand on descend (#884). iOS 27 la replie au défilement, et les boutons quittaient
    /// l'écran comme l'arbre d'accessibilité. Une page ordinaire garde ce repli ; avant iOS 27, rien.
    @ViewBuilder
    func barreDeFeuille() -> some View {
        // Absent du SDK de la CI (Xcode 26), comme `UIHinge` (`Posture`).
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
