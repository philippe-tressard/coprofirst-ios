// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// Après une connexion réussie, l'entrée reconstruit un instant la connexion préremplie derrière la résidence
// (#787) : elle ne prend pas le focus tant qu'une résidence est ouverte.

@MainActor
@Suite(.serialized) struct FocusDeLaConnexionTests {
    @Test(arguments: [false, true])
    func laConnexionPreremplieNePrendLeFocusQueSansResidenceOuverte(ouverte: Bool) async throws {
        let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
        let parcours = Parcours(
            service: ServiceSimule(delai: .milliseconds(1)),
            connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
        let residence = ServiceSimule.residence
        parcours.reconnue = residence
        if ouverte { parcours.ouvrir(residence) }
        let vue = ConnexionView(
            preremplissage: .init(installation: residence, email: "resident@example.com", parMotDePasse: true)
        )
        .environment(parcours)
        .environment(Reseau(fige: true))
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let fenetre = UIWindow(windowScene: scene)
        fenetre.rootViewController = UIHostingController(rootView: vue)
        fenetre.makeKeyAndVisible()
        defer { fenetre.isHidden = true }

        // Le focus se pose 450 ms après l'apparition : attendu jusqu'à 12 s (CI chargée), son absence jusqu'à 1,5 s.
        for _ in 0..<(ouverte ? 75 : 600) where !aLeFocus(fenetre) {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(aLeFocus(fenetre) == !ouverte)
    }

    private func aLeFocus(_ vue: UIView) -> Bool {
        vue.isFirstResponder || vue.subviews.contains(where: aLeFocus)
    }
}
