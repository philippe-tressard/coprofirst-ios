// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'on a écrit **dans une page**, sans feuille (#863) : une réponse, un vote, une question.
///
/// La saisie vit dans un `@State` de l'écran ; or une mise qui change (pliage, Split View, rotation
/// d'une liste et de sa fiche) reconstruit la page, et le texte partait avec elle. Une feuille retient
/// la mise (`MiseHorsFeuille`) ; une page, non : ce qui s'y écrit se garde ici, et revient quand on
/// revient sur le même élément.
///
/// **En mémoire seulement**, jamais sur le disque, et pour la résidence ouverte : tout s'efface à
/// l'ouverture d'une résidence, à la déconnexion et quand la session tombe. Aucun mot de passe n'y
/// entre. Pas observée : la saisie reste au `@State` de l'écran, rien ne se recalcule à la frappe.
@MainActor
final class MemoireDesBrouillons {
    private var cases: [String: AnyHashable] = [:]

    func reprendre<Valeur: Hashable>(_ type: Valeur.Type, sous cle: String) -> Valeur? {
        cases[cle]?.base as? Valeur
    }

    /// `nil` efface la case.
    func noter<Valeur: Hashable>(_ valeur: Valeur?, sous cle: String) {
        cases[cle] = valeur.map(AnyHashable.init)
    }

    /// Un envoi part : la case se vide AVANT la réponse, une page reconstruite pendant l'envoi ne
    /// remontre pas ce qui part. Sur un échec, `remettre`.
    func oublier(_ cle: String) { cases[cle] = nil }

    /// L'envoi a échoué : la saisie revient, sauf si l'on a déjà écrit autre chose à sa place.
    func remettre<Valeur: Hashable>(_ valeur: Valeur, sous cle: String) {
        if cases[cle] == nil { cases[cle] = AnyHashable(valeur) }
    }

    func oublier() { cases = [:] }
}

private struct BrouillonGarde<Valeur: Hashable>: ViewModifier {
    let cle: String
    @Binding var valeur: Valeur
    let vide: Valeur
    @Environment(Parcours.self) private var parcours

    func body(content: Content) -> some View {
        content
            .onAppear {
                if valeur == vide, let garde = parcours.brouillons.reprendre(Valeur.self, sous: cle) {
                    valeur = garde
                }
            }
            .onChange(of: valeur) { _, nouvelle in
                parcours.brouillons.noter(nouvelle == vide ? nil : nouvelle, sous: cle)
            }
    }
}

extension View {
    /// Garde `valeur` à travers une reconstruction de la page (#863). `cle` nomme le champ ET l'élément
    /// (« reponse.idee.5 ») ; `vide` ne se garde pas. À l'envoi : `brouillons.oublier(cle)`, et `remettre` sur un échec.
    func brouillonGarde<Valeur: Hashable>(_ cle: String, _ valeur: Binding<Valeur>, vide: Valeur) -> some View {
        modifier(BrouillonGarde(cle: cle, valeur: valeur, vide: vide))
    }
}
