// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import Testing

@testable import CoproFirst

/// Ce qu'une vue occupe une fois rendue, à une largeur et une taille de texte données.
@MainActor
enum MesureDeRendu {
    static func hauteur(_ vue: some View, largeur: CGFloat, _ taille: DynamicTypeSize = .large) throws -> CGFloat {
        let contenu = vue.frame(width: largeur).fixedSize(horizontal: false, vertical: true).dynamicTypeSize(taille)
        return try #require(ImageRenderer(content: contenu).uiImage).size.height
    }

    /// Aucun texte de `vue` ne passe à la ligne : elle garde sa hauteur quand on lui interdit la
    /// deuxième ligne de texte. Le critère ne vaut que si chaque texte tient en entier sur la sienne.
    static func surUneLigne(_ vue: some View, largeur: CGFloat, _ taille: DynamicTypeSize = .large) throws -> Bool {
        try hauteur(vue, largeur: largeur, taille) == hauteur(vue.lineLimit(1), largeur: largeur, taille)
    }
}
