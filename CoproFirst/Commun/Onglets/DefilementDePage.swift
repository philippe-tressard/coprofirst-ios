// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension EnvironmentValues {
    /// Le défilement de la page à onglets, pour qu'un onglet amène un élément à l'écran.
    @Entry var defilementDePage: ScrollViewProxy?
}

/// L'ancre d'un lot dans une page qui défile, distincte de tout autre identifiant.
struct AncreDeLot: Hashable {
    let id: Int
}
