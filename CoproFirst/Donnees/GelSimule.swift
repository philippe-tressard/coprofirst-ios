// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

#if DEBUG
import UIKit

/// `-gel <retard>:<durée>` (ms) : à chaque doigt posé sur une FEUILLE, l'app se fige `durée`,
/// `retard` après le contact — le runner chargé de la CI, qui a figé l'app 1 s au milieu d'un
/// défilement (#801). Posé sous les écrans, à l'arrivée des évènements : aucun geste ni aucune
/// vue ne s'ajoute à ce que le test juge. La fenêtre s'identifie `gel.joue` une fois l'app
/// figée : un test vert prouve ainsi que le gel a eu lieu.
@MainActor
enum GelSimule {
    fileprivate static var gel: (retard: TimeInterval, duree: TimeInterval)?

    static func armer(_ valeur: String?) {
        let ms = (valeur ?? "").split(separator: ":").compactMap { Double($0) }
        guard ms.count == 2, gel == nil,
            let origine = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.sendEvent(_:))),
            let suivi = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.envoyerPuisFiger(_:)))
        else { return }
        gel = (ms[0] / 1000, ms[1] / 1000)
        method_exchangeImplementations(origine, suivi)
    }
}

extension UIApplication {
    /// Échangée avec `sendEvent(_:)` : s'appeler elle-même, c'est appeler l'originale.
    @objc fileprivate func envoyerPuisFiger(_ evenement: UIEvent) {
        envoyerPuisFiger(evenement)
        guard let gel = GelSimule.gel,
            let fenetre = evenement.allTouches?.first(where: { $0.phase == .began })?.window,
            fenetre.rootViewController?.presentedViewController != nil
        else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + gel.retard) {
            Thread.sleep(forTimeInterval: gel.duree)
            fenetre.accessibilityIdentifier = "gel.joue"
        }
    }
}
#endif
