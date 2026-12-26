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
struct TraceDuFocus {
    /// `prevue` : l'écran est prérempli, le focus ira au mot de passe ; `affectation` : juste avant de le
    /// poser ; `retenue` : une résidence est ouverte devant, il n'est pas posé (#787) ; `retour` : le courriel
    /// est validé au clavier, juste avant de demander le mot de passe.
    enum Moment: String { case prevue, affectation, retenue, retour, changement, clavier, releve, disparition }
    enum Champ: String { case aucun, courriel, motDePasse }

    fileprivate static let active = ProcessInfo.processInfo.arguments.contains("-api-simulee")
    /// Les relevés, en secondes l'un après l'autre : 1, 5 et 15 s.
    fileprivate static let attentes = [1, 4, 10]
    private static var dernier = 0

    /// Une connexion réussie en reconstruit une, préremplie, derrière elle : chaque écran a son numéro.
    private let ecran: Int

    init() {
        Self.dernier += 1
        ecran = Self.dernier
    }

    func noter(_ moment: Moment, _ champ: Champ) {
        guard Self.active else { return }
        let app =
            switch UIApplication.shared.applicationState {
            case .active: "active"
            case .inactive: "inactive"
            case .background: "arriere-plan"
            @unknown default: "inconnue"
            }
        let fenetres = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let premier = fenetres.contains(where: Self.portePremierRepondant) ? "oui" : "non"
        NSLog(
            "Trace du focus : %@ ecran=%d champ=%@ app=%@ premier=%@",  // langue : au journal, jamais affiché
            moment.rawValue, ecran, champ.rawValue, app, premier)
    }

    /// Le chemin de la touche Retour, le seul d'un écran sans courriel retenu : ses relevés se comptent d'ELLE.
    /// Ceux de l'apparition sont passés quand un runner lent finit de taper.
    func suivreRetour(_ champ: @escaping @MainActor () -> Champ) {
        guard Self.active else { return }
        noter(.retour, champ())
        Task {
            for attente in Self.attentes {
                try? await Task.sleep(for: .seconds(attente))
                noter(.releve, champ())
            }
        }
    }

    private static func portePremierRepondant(_ vue: UIView) -> Bool {
        vue.isFirstResponder || vue.subviews.contains(where: portePremierRepondant)
    }
}

/// Chaque changement du focus, chaque arrivée du clavier, la disparition de l'écran, et un relevé
/// après 1, 5 et 15 s : un focus jamais pris ne change rien, et ne se verrait pas autrement.
struct SuiviDuFocus: ViewModifier {
    let trace: TraceDuFocus
    let champ: TraceDuFocus.Champ
    @State private var releves = 0

    func body(content: Content) -> some View {
        content
            .onChange(of: champ) { _, nouveau in trace.noter(.changement, nouveau) }
            .onChange(of: releves) { trace.noter(.releve, champ) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                trace.noter(.clavier, champ)
            }
            .onDisappear { trace.noter(.disparition, champ) }
            .task {
                guard TraceDuFocus.active else { return }
                for attente in TraceDuFocus.attentes {
                    guard (try? await Task.sleep(for: .seconds(attente))) != nil else { return }
                    releves += 1
                }
            }
    }
}
#endif
