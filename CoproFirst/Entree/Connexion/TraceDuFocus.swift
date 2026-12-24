// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

#if DEBUG
import SwiftUI

/// Ce que devient le curseur de la connexion, au journal du simulateur (#736) : sur un runner lent, il
/// n'attend parfois pas dans le mot de passe, et rien ne dit pourquoi. Lu par `scripts/trace_focus.py`.
///
/// Builds de test seulement, et sous `-api-simulee` seule. Que des valeurs FERMÉES : l'état de l'app et
/// celui du focus — ni courriel, ni mot de passe, ni résidence ne peuvent y entrer. `verifier-simule.py`
/// la refuse hors de `#if DEBUG`, `trace_focus.py archive` dans une archive.
@MainActor
enum TraceDuFocus {
    enum Moment: String { case apparition, affectation, changement, clavier, releve }
    enum Champ: String { case aucun, courriel, motDePasse }

    private static let active = ProcessInfo.processInfo.arguments.contains("-api-simulee")

    static func noter(_ moment: Moment, _ champ: Champ) {
        guard active else { return }
        let app =
            switch UIApplication.shared.applicationState {
            case .active: "active"
            case .inactive: "inactive"
            case .background: "arriere-plan"
            @unknown default: "inconnue"
            }
        let fenetres = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let premier = fenetres.contains(where: portePremierRepondant) ? "oui" : "non"
        NSLog(
            "Trace du focus : %@ champ=%@ app=%@ premier=%@",  // langue : une ligne de journal, jamais affichée
            moment.rawValue, champ.rawValue, app, premier)
    }

    /// L'apparition, puis un relevé après 1, 5 et 15 s : un focus jamais pris ne change rien, et
    /// ne se verrait pas autrement.
    static func suivre(_ champ: @escaping @MainActor () -> Champ) {
        guard active else { return }
        noter(.apparition, champ())
        Task {
            for attente in [1, 4, 10] {
                try? await Task.sleep(for: .seconds(attente))
                noter(.releve, champ())
            }
        }
    }

    private static func portePremierRepondant(_ vue: UIView) -> Bool {
        vue.isFirstResponder || vue.subviews.contains(where: portePremierRepondant)
    }
}

extension View {
    /// Chaque changement du focus, et chaque arrivée du clavier.
    func traceDuFocus(_ champ: TraceDuFocus.Champ) -> some View {
        onChange(of: champ) { _, nouveau in TraceDuFocus.noter(.changement, nouveau) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                TraceDuFocus.noter(.clavier, champ)
            }
    }
}
#endif
