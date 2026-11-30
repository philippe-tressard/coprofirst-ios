// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que l'appareil dit de lui-même, lu une fois (`FaitsAppareil.actuels`, iPhone et Apple TV) :
/// la fonction qui en tire la classe déclarée à la mesure d'audience
/// (`AppareilAudience.deduire`, #229) reste pure, et se teste sans l'appareil.
///
/// La montre n'a rien à lire : elle est `appleWatch` par sa cible (`MesureAudience.deLaMontre`, #456).
struct FaitsAppareil: Equatable, Sendable {
    /// La cible tvOS — la TV d'un compte (#443, #456), l'écran de hall (#218).
    var tele = false
    /// Une app iPhone ouverte sur un Mac à puce Apple (`isiOSAppOnMac`).
    var surMac = false
    /// Une app iPhone ouverte sur Vision Pro (`isiOSAppOnVision`, iOS 26.1 ; avant, l'idiome).
    var surVision = false
    /// `UIDevice.model` : « iPhone », « iPad » — la famille, jamais le modèle précis.
    var modele = ""
}

extension AppareilAudience {
    /// La classe d'appareil que déclare l'app, des faits de l'appareil — la plus précise
    /// d'abord : une app iPhone sur Mac ou sur Vision Pro n'est ni un iPhone ni un iPad.
    ///
    /// ⚠️ L'iPad se lit dans le MODÈLE : en mode compatibilité, l'idiome reste `.phone`.
    static func deduire(_ faits: FaitsAppareil) -> AppareilAudience {
        if faits.tele { return .appleTv }
        if faits.surMac { return .mac }
        if faits.surVision { return .vision }
        if faits.modele.hasPrefix("iPad") { return .ipad }
        return .iphone
    }
}
