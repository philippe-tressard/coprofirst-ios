// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics

/// Les photos d'une tuile ouverte, en rangée (#928) : leurs largeurs à hauteur fixe, et le décalage
/// qui les fait passer quand elles ne tiennent pas toutes — calculé, sans vue ni horloge, comme le
/// défilement du texte, que cette rangée suit (`DefilementDeLecture`).
///
/// Une photo se voit toujours ENTIÈRE : jamais plus large que la fenêtre (un panorama y perd de la
/// hauteur), et un pas à la main ou une page du mouvement réduit s'arrêtent au bord d'une photo.
struct RangeeDePhotos: Equatable, Sendable {
    /// La place d'une photo qu'on n'a pas encore, ou qui ne se lit pas : le paysage d'un téléphone.
    static let proportionParDefaut: CGFloat = 4 / 3

    let hauteur = MiseTV.photoEnRangee
    let joint: CGFloat
    /// Largeur sur hauteur de chaque photo.
    private var proportions: [CGFloat]
    /// Les rangs dont la lecture a répondu, photo ou refus.
    private(set) var repondues: Set<Int> = []
    private(set) var decalage: CGFloat = 0
    /// La largeur de la fenêtre qui montre la rangée.
    var largeurVue: CGFloat = 0 { didSet { borner() } }

    init(nombre: Int, joint: CGFloat = MiseTV.joint) {
        proportions = Array(repeating: Self.proportionParDefaut, count: nombre)
        self.joint = joint
    }

    var nombre: Int { proportions.count }
    /// Une photo au moins n'a pas répondu : la rangée attend d'avoir ses vraies largeurs.
    var enChargement: Bool { repondues.count < nombre }

    /// La largeur affichée de chaque photo, bornée à la fenêtre.
    var largeurs: [CGFloat] {
        proportions.map { proportion in
            let largeur = hauteur * proportion
            return largeurVue > 0 ? min(largeur, largeurVue) : largeur
        }
    }

    /// Le plus grand décalage : la dernière photo au bord droit de la fenêtre.
    var decalageMax: CGFloat {
        guard nombre > 0, largeurVue > 0 else { return 0 }
        return max(0, largeurs.reduce(0, +) + joint * CGFloat(nombre - 1) - largeurVue)
    }
    /// Elles ne tiennent pas toutes : la rangée défile.
    var defile: Bool { decalageMax > 0 }
    var aLaFin: Bool { decalage >= decalageMax }

    /// Les photos entières à l'écran, du premier au dernier rang ; `nil` au milieu d'un glissement
    /// qui n'en montre aucune.
    var entieres: ClosedRange<Int>? {
        let vues = bords.enumerated().filter { _, bord in
            bord.debut >= decalage - 1 && bord.fin <= decalage + largeurVue + 1
        }.map(\.offset)
        guard let premiere = vues.first, let derniere = vues.last else { return nil }
        return premiere...derniere
    }

    /// La lecture de cette photo a répondu ; sans proportion, elle ne se lit pas et garde sa place.
    mutating func recevoir(_ rang: Int, proportion: CGFloat?) {
        guard proportions.indices.contains(rang) else { return }
        if let proportion, proportion > 0 { proportions[rang] = proportion }
        repondues.insert(rang)
        borner()
    }

    /// Le glissement continu : `pas` points de plus.
    mutating func glisser(_ pas: CGFloat) { decalage = min(decalage + pas, decalageMax) }

    /// La page suivante (le mouvement réduit) : la première photo coupée à droite passe à gauche.
    mutating func pageSuivante() {
        let coupee = bords.first { $0.fin > decalage + largeurVue + 1 }
        decalage = min(coupee?.debut ?? decalageMax, decalageMax)
    }

    /// D'une photo à la suivante, ou à la précédente : elle vient au bord gauche.
    mutating func suivante() {
        decalage = min(bords.first { $0.debut > decalage + 1 }?.debut ?? decalageMax, decalageMax)
    }
    mutating func precedente() {
        decalage = bords.last { $0.debut < decalage - 1 }?.debut ?? 0
    }

    mutating func revenirAuDebut() { decalage = 0 }

    /// Où commence et finit chaque photo, depuis le début de la rangée.
    private var bords: [(debut: CGFloat, fin: CGFloat)] {
        var debut: CGFloat = 0
        return largeurs.map { largeur in
            defer { debut += largeur + joint }
            return (debut, debut + largeur)
        }
    }

    private mutating func borner() { decalage = min(decalage, decalageMax) }
}
