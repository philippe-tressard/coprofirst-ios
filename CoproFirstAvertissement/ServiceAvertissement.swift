// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import UserNotifications

/// L'extension de notification (#809) : iOS la réveille à l'arrivée d'une alerte ⚡, avant de
/// l'afficher. Elle lit l'alerte sur la résidence et rend la bannière détaillée ; au moindre doute,
/// la notification s'affiche telle que reçue. Tout ce qui décide vit dans `BanniereDetaillee`, que
/// l'app compile et teste.
final class ServiceAvertissement: UNNotificationServiceExtension {
    private var remise: RemiseUnique?
    private var lecture: Task<Void, Never>?

    override func didReceive(
        _ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        let remise = RemiseUnique(request.content, contentHandler)
        self.remise = remise
        guard let abonnement = request.content.userInfo[BanniereDetaillee.cleAbonnement] as? String,
            let fiche = CoffreDAvertissement().fiche(abonnement)
        else { return remise.faire(nil) }
        lecture = Task { remise.faire(await BanniereDetaillee.lire(fiche)) }
    }

    override func serviceExtensionTimeWillExpire() {
        lecture?.cancel()
        remise?.faire(nil)
    }
}
