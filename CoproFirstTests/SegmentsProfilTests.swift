// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Testing
import UIKit

@testable import CoproFirst

/// Les segments du Profil (Langue, Apparence) se lisent en entier sur le plus petit iPhone (#815).
@MainActor
struct SegmentsProfilTests {
    /// Un iPhone de 375 pt, moins les marges de la liste et celles de la rangée.
    private static let largeur: CGFloat = 375 - 2 * 16 - 2 * 16

    /// Les libellés que le système coupe à cette largeur : plus larges que la place qu'il leur donne.
    static func coupes(_ titres: [String]) -> [String] {
        let choix = UISegmentedControl(items: titres)
        choix.frame = CGRect(x: 0, y: 0, width: largeur, height: 32)
        choix.selectedSegmentIndex = 0
        choix.layoutIfNeeded()
        let libelles = tousLesLibelles(choix)
        #expect(Set(libelles.compactMap(\.text)) == Set(titres), "chaque segment a été mesuré")
        return libelles.filter { $0.intrinsicContentSize.width > $0.bounds.width + 0.5 }.compactMap(\.text)
    }

    private static func tousLesLibelles(_ vue: UIView) -> [UILabel] {
        vue.subviews.flatMap { ($0 as? UILabel).map { [$0] } ?? tousLesLibelles($0) }
    }

    @Test func laMesureVoitUnLibelleCoupe() {
        let long = "Automatiquement automatique"
        #expect(Self.coupes([long, "Clair", "Sombre"]) == [long])
    }

    @Test func lesChoixDeLangueSeLisentEnEntier() {
        #expect(Self.coupes(ChoixLangue.offerts.map(\.segment)) == [])
        let automatique = Langue.texte("Automatique", dans: .en)
        let enAnglais = ChoixLangue.offerts.map { $0 == .automatique ? automatique : $0.segment }
        #expect(Self.coupes(enAnglais) == [])
    }

    @Test func lesChoixDeThemeSeLisentEnEntier() {
        #expect(Self.coupes(TablesProfil.optionsTheme.map(\.libelle)) == [])
    }
}
