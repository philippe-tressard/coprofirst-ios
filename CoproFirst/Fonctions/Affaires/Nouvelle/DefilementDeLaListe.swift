// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

/// Le doigt qui vient de se lever faisait-il DÉFILER la liste (#801) ? D'ordinaire, défiler annule
/// l'appui d'un bouton. Si l'app se fige sous le doigt, le glissé et le relevé lui arrivent
/// ensemble : la liste défile ET le bouton agit. Un choix écrit dans une saisie le vérifie donc.
@MainActor
final class DefilementDeLaListe {
    fileprivate(set) weak var liste: UIScrollView?

    /// Le geste de la liste a pris ce doigt : il a commencé, ou il s'achève avec lui. Après un toucher
    /// il est en échec, et au repos sous VoiceOver ou au clavier. Liste introuvable : `false`, le bouton agit.
    var aPrisLeDoigt: Bool {
        switch liste?.panGestureRecognizer.state {
        case .began, .changed, .ended, .cancelled: true
        default: false
        }
    }
}

extension View {
    /// Donne à `defilement` la liste qui porte cette vue, sans rien ajouter sous le doigt.
    func suitLeDefilement(_ defilement: DefilementDeLaListe) -> some View {
        background(RepereDeListe(defilement: defilement).accessibilityHidden(true))
    }
}

private struct RepereDeListe: UIViewRepresentable {
    let defilement: DefilementDeLaListe

    func makeUIView(context: Context) -> Repere { Repere(defilement) }
    func updateUIView(_ vue: Repere, context: Context) {}

    final class Repere: UIView {
        private let defilement: DefilementDeLaListe

        init(_ defilement: DefilementDeLaListe) {
            self.defilement = defilement
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            var vue = superview
            while let parente = vue, !(parente is UIScrollView) { vue = parente.superview }
            defilement.liste = vue as? UIScrollView
        }
    }
}
