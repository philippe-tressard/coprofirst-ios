// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import UIKit
import UserNotifications

/// Le délégué de l'app, pour ce que SwiftUI ne sert pas : le jeton d'APNs, et la
/// notification touchée — y compris celle qui lance l'app à froid (le délégué du centre
/// est posé dès `didFinishLaunching`, avant que la notification soit remise).
final class DelegueApp: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let push = Lancement.push(ProcessInfo.processInfo.arguments)

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let centre = UNUserNotificationCenter.current()
        centre.delegate = self
        // Aperçus masqués dans les Réglages : la phrase neutre, jamais le texte de l'alerte (#809).
        centre.setNotificationCategories([
            UNNotificationCategory(
                identifier: BanniereDetaillee.categorie, actions: [], intentIdentifiers: [],
                hiddenPreviewsBodyPlaceholder: TextesPush.sansApercu, options: []),
        ])
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken jeton: Data) {
        Task { await push.jetonRecu(jeton) }
    }

    /// Sans jeton (simulateur sans APNs, réseau), rien : la cloche reste (spec push N9).
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError erreur: Error) {}

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let abonnement = notification.request.content.userInfo[BanniereDetaillee.cleAbonnement] as? String
        return await push.presentation(abonnement: abonnement)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive reponse: UNNotificationResponse
    ) async {
        await push.touchee(AlerteTouchee(reponse.notification.request.content.userInfo))
    }

    /// ⌘F, la commande « Rechercher » du système : son action `find:` arrive ici par la chaîne
    /// des répondeurs, que SwiftUI prolonge jusqu'au délégué ; elle ouvre la recherche de
    /// l'écran (`RechercheAuClavier.swift`, #223). Dans le corps de la classe : c'est sous
    /// cette forme que sa réception a été tracée au simulateur iPad (23/11/2026).
    @objc func find(_ sender: Any?) { RecherchesMontees.partagees.ouvrirLaDerniere() }
}
