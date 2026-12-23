// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Une feuille de la charte, écrite une fois (#223) : sur iPhone, à mi-hauteur puis
    /// pleine, sa poignée visible ; sur iPad (classe régulière), le système la présente en
    /// feuille de formulaire centrée — les crans n'y ont pas cours.
    ///
    /// `pleine: true` : une liste longue s'ouvre d'emblée à pleine hauteur — à mi-hauteur, ce qu'on
    /// déplie en bas tombait hors de l'écran, le toucher semblait sans effet (#754).
    func feuilleACrans(pleine: Bool = false) -> some View {
        presentationDetents(pleine ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
    }
}
