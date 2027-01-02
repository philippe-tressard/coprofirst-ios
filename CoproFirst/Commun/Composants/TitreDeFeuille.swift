// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI
import UIKit

/// Où se lit le titre d'une `FeuilleDeSaisie` : dans la barre s'il y tient en entier entre ses deux boutons, sinon en
/// tête du contenu (#911). Sur un iPhone, « Corriger la fiche » s'y coupait à la taille par défaut (« Corriger la
/// fic… ») ; aux tailles d'accessibilité, aucun titre n'y tient (#900). La barre dit toujours le titre ENTIER à
/// l'accessibilité : rien, à l'écran, ne dit qu'elle le coupe — il se mesure.
enum TitreDeFeuille {
    /// De chaque côté de la barre, avant le premier bouton.
    private static let bord: CGFloat = 16
    /// Ce que la capsule d'un bouton ajoute à son libellé, les deux côtés réunis.
    private static let capsule: CGFloat = 34
    /// Entre un bouton et le titre.
    private static let ecart: CGFloat = 12

    /// `verbe` : le bouton de droite (« Enregistrer », « Confirmer »…). Sans largeur encore mesurée, la barre le garde.
    @MainActor
    static func enTete(_ titre: String, verbe: String, largeur: CGFloat?, taille: DynamicTypeSize) -> Bool {
        if taille.isAccessibilitySize { return true }
        guard let largeur else { return false }
        return largeurDuTitre(titre, en: taille) > place(verbe: verbe, largeur: largeur, taille: taille)
    }

    /// Ce que les deux boutons laissent au titre, dans une feuille de cette largeur.
    static func place(verbe: String, largeur: CGFloat, taille: DynamicTypeSize) -> CGFloat {
        let boutons = TexteSansCoupure.largeurDe(TextesFeuille.annuler, en: taille)
            + TexteSansCoupure.largeurDe(verbe, en: taille, poids: .semibold) + 2 * capsule
        return largeur - boutons - 2 * (bord + ecart)
    }

    /// La largeur du titre dans la police de la barre (`ApparenceNavigation`).
    @MainActor
    static func largeurDuTitre(_ titre: String, en taille: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(taille))
        let police = ApparenceNavigation.serif(.headline, graisse: .semibold, traits: traits)
        return ceil((titre as NSString).size(withAttributes: [.font: police]).width)
    }
}
