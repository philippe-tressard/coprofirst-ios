// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

extension View {
    /// Une barre posée sous le grand titre d'une page : les onglets de Mes affaires et de Ma
    /// résidence, les rubriques de la Communauté. AU-DESSUS du contenu, dans une pile : le
    /// contenu défile dessous, le grand titre reste net. En marge (`safeAreaBar`), l'effet de
    /// bord du système floutait le grand titre sous iOS 26.5 (#648) ; en encart
    /// (`safeAreaInset`), le contenu remontait sous le titre replié.
    ///
    /// Posée SANS condition, comme `BandeauHorsLigne` : une barre vide n'occupe rien. Un `if`
    /// sur sa présence donnerait à la page deux identités (#279).
    func barreSousLeTitre(@ViewBuilder _ barre: () -> some View) -> some View {
        modifier(BarreSousLeTitre(barre: barre()))
    }
}

struct BarreSousLeTitre<Barre: View>: ViewModifier {
    let barre: Barre

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            barre
            content
        }
        // Le fond de la PAGE, barre et contenu : le seul de Mes dossiers (#883).
        .fondDePage()
    }
}
