// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Applique `langue` à tout ce qui est dessous — à poser UNE fois, à la racine (#540) :
    /// - l'environnement (`locale`) : `Text`, `Button`, `Label`… y lisent leur traduction,
    ///   et les formats du système leur forme ;
    /// - la langue courante (`Langue.courante`), AVANT que les vues du dessous se calculent :
    ///   `Langue.texte(_:)` et `FormatsDuSite` la lisent ;
    /// - une reconstruction quand elle change : un texte déjà résolu ne se relit pas seul.
    ///   L'état de navigation vit au `Parcours`, au-dessus : il demeure.
    func langueAppliquee(_ langue: Langue) -> some View {
        Langue.appliquer(langue)
        return environment(\.locale, langue.locale).id(langue)
    }
}
