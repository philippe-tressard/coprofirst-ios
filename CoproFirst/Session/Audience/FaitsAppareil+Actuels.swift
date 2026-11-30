// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import UIKit

/// Les faits de CET appareil, par UIKit : l'iPhone (et l'iPad, le Mac, Vision Pro) et l'Apple
/// TV. La montre n'a pas UIKit, ni rien à déduire (`FaitsAppareil`).
extension FaitsAppareil {
    @MainActor static var actuels: FaitsAppareil {
        let processus = ProcessInfo.processInfo
        var surVision = UIDevice.current.userInterfaceIdiom == .vision
        if #available(iOS 26.1, tvOS 26.1, *) { surVision = surVision || processus.isiOSAppOnVision }
        #if os(tvOS)
        let tele = true
        #else
        let tele = false
        #endif
        return FaitsAppareil(
            tele: tele, surMac: processus.isiOSAppOnMac, surVision: surVision, modele: UIDevice.current.model)
    }
}

extension AppareilAudience {
    /// La classe que déclare CET appareil.
    @MainActor static var deCetAppareil: AppareilAudience { .deduire(.actuels) }
}
