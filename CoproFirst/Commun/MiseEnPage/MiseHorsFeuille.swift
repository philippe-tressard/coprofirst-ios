// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

/// **La mise en page ne change pas sous une feuille** (#860).
///
/// Changer de mise — barre du bas, barre latérale, carnet, liste et fiche côte à côte ou l'une
/// sur l'autre — reconstruit les pages, leurs `@State` compris : la feuille qu'une page avait
/// ouverte se fermait avec ce qu'on y écrivait, dès qu'on refermait un iPhone pliable ou qu'on
/// tournait un iPad. Tout ce qui DÉCIDE d'une mise se pose donc par `poserHorsFeuille` : la
/// valeur nouvelle attend que la feuille se ferme. Écrit une fois, pour toutes les feuilles.
@MainActor
enum FeuilleALEcran {
    /// Une fenêtre de l'app présente quelque chose : feuille, alerte, confirmation, Coup d'œil,
    /// feuille de partage.
    static var presente: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .contains { $0.rootViewController?.presentedViewController != nil }
    }

    /// Le pas auquel une mise en attente regarde si la feuille est fermée : SwiftUI n'annonce
    /// pas la fermeture d'une présentation qu'un autre écran a ouverte.
    static let pas = Duration.milliseconds(200)
}

private struct PoseHorsFeuille<Valeur: Equatable & Sendable>: ViewModifier {
    let valeur: Valeur?
    let poser: @MainActor (Valeur) -> Void
    /// La première valeur connue ne s'attend pas : il n'y a pas encore de mise à protéger.
    @State private var posee = false

    func body(content: Content) -> some View {
        content
            // Sans feuille, tout de suite, dans la même passe.
            .onChange(of: valeur, initial: true) { _, nouvelle in
                if let nouvelle, !posee || !FeuilleALEcran.presente { appliquer(nouvelle) }
            }
            // Sous une feuille, à sa fermeture. Une valeur plus récente remplace l'attente.
            .task(id: valeur) {
                guard let valeur else { return }
                while FeuilleALEcran.presente {
                    try? await Task.sleep(for: FeuilleALEcran.pas)
                    if Task.isCancelled { return }
                }
                if !Task.isCancelled { appliquer(valeur) }
            }
    }

    private func appliquer(_ nouvelle: Valeur) {
        posee = true
        poser(nouvelle)
    }
}

/// La classe de taille que lisent les pages, tenue sous une feuille.
private struct ClasseHorsFeuille: ViewModifier {
    @Environment(\.horizontalSizeClass) private var classe
    @State private var tenue: UserInterfaceSizeClass?

    func body(content: Content) -> some View {
        content
            .environment(\.horizontalSizeClass, tenue ?? classe)
            .poserHorsFeuille(classe) { tenue = $0 }
    }
}

extension View {
    /// Pose `valeur` à chaque changement — tout de suite, ou à la fermeture de la feuille
    /// ouverte. Pour tout ce qui décide d'une mise en page. `nil` : pas encore mesurée.
    func poserHorsFeuille<Valeur: Equatable & Sendable>(
        _ valeur: Valeur?, _ poser: @escaping @MainActor (Valeur) -> Void
    ) -> some View {
        modifier(PoseHorsFeuille(valeur: valeur, poser: poser))
    }

    /// Les vues d'en dessous gardent leur classe de taille horizontale tant qu'une feuille
    /// est ouverte.
    func classeTenueHorsFeuille() -> some View {
        modifier(ClasseHorsFeuille())
    }
}
