// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La peinture du plan, à UN endroit. PROVISOIRE : les couleurs des zones et les pictogrammes des signes sont
/// ceux des tables `teintesPlan` et `signesPlan` du serveur (coprofirst#4048), à générer dès leur publication —
/// d'ici là, tout est neutre et seul le lot en valeur se distingue.
enum TeintesDuPlan {
    static func fond(_ teinte: String, _ palette: Palette) -> Color { palette.surface }
    static func trait(_ teinte: String, _ palette: Palette) -> Color { palette.textMuted }
    static func symbole(_ signe: String) -> String { "mappin" }
}
