// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// La mise ne change pas sous une feuille (#860) : le pliable refermé et l'iPad tourné passent par ce
// même geste. La CI n'a pas de pliable : la règle se juge ici, sur une présentation quelconque.

@MainActor
@Suite(.serialized) struct MiseHorsFeuilleTests {
    @Observable final class Mise {
        var valeur = 1
        var posees: [Int] = []
    }

    private struct Temoin: View {
        let mise: Mise

        var body: some View {
            Color.clear.poserHorsFeuille(mise.valeur) { mise.posees.append($0) }
        }
    }

    @Test func uneValeurNouvelleAttendLaFermetureDeLaFeuille() async throws {
        let mise = Mise()
        let fenetre = try ouvrir(UIHostingController(rootView: Temoin(mise: mise)))
        defer { fermer(fenetre) }
        try await attendre { mise.posees.last == 1 }

        presenter(sur: fenetre)
        try await attendre { FeuilleALEcran.presente }
        mise.valeur = 2
        try await Task.sleep(for: FeuilleALEcran.pas * 3)
        #expect(!mise.posees.contains(2), "sous la feuille, rien ne change")

        mise.valeur = 3
        fenetre.rootViewController?.dismiss(animated: false)
        try await attendre { mise.posees.last == 3 }
        #expect(mise.posees.last == 3, "la feuille fermée, la dernière valeur")
        #expect(!mise.posees.contains(2), "la valeur dépassée ne se pose jamais")
    }

    @Test func laPremiereValeurNAttendPas() async throws {
        let dessous = try ouvrir(UIViewController())
        defer { fermer(dessous) }
        presenter(sur: dessous)
        try await attendre { FeuilleALEcran.presente }

        let mise = Mise()
        let fenetre = try ouvrir(UIHostingController(rootView: Temoin(mise: mise)))
        defer { fermer(fenetre) }
        try await attendre { !mise.posees.isEmpty }

        #expect(mise.posees == [1])
    }

    private func ouvrir(_ racine: UIViewController) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let fenetre = UIWindow(windowScene: scene)
        fenetre.rootViewController = racine
        fenetre.makeKeyAndVisible()
        return fenetre
    }

    private func presenter(sur fenetre: UIWindow) {
        let feuille = UIViewController()
        feuille.modalPresentationStyle = .pageSheet
        fenetre.rootViewController?.present(feuille, animated: false)
    }

    /// Une présentation laissée là retiendrait la mise des essais suivants.
    private func fermer(_ fenetre: UIWindow) {
        fenetre.rootViewController?.dismiss(animated: false)
        fenetre.isHidden = true
    }

    private func attendre(_ condition: () -> Bool) async throws {
        for _ in 0..<600 where !condition() {
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
