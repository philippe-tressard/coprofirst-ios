// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Le stock d'un consommable au faux serveur (#927) — `consommer` et `reapprovisionner` de
/// `utils/materiel/gestes.py` : ils ne changent que la quantité, et refusent avec les phrases du serveur.
extension ServiceSimule {
    /// Un de moins. Qui l'a pris ne se note pas : la fiche dit quand on a vu le stock, sans nom.
    func consommer(_ objet: Int) throws -> ObjetCommun {
        let instant = maintenant
        return try changer(objet) { fiche, _ in
            guard fiche.estStock else { throw MaterielSimule.pasUnStock }
            guard fiche.quantite > 0 else { throw MaterielSimule.stockEpuise }
            fiche.quantite -= 1
            fiche.vuLe = instant
            fiche.vuParNom = nil
        }
    }

    func reapprovisionner(_ objet: Int, nombre: Int, par nom: String) throws -> ObjetCommun {
        let instant = maintenant
        return try changer(objet) { fiche, _ in
            guard fiche.estStock else { throw MaterielSimule.pasUnStock }
            try MaterielSimule.exiger(fiche.quantite + nombre, d: fiche)
            fiche.quantite += nombre
            fiche.vuLe = instant
            fiche.vuParNom = nom
        }
    }
}

extension MaterielSimule {
    static var stockEpuise: ErreurService { conflit("Le stock est épuisé : rafraîchissez la page.") }
    static var pasUnStock: ErreurService { invalide("Cette fiche n'est pas un stock de consommables.") }
    static var stockNeSeRendPas: ErreurService {
        invalide("Un consommable ne se rend pas : prenez-le dans le stock.")
    }
    static var stockSansPanne: ErreurService {
        invalide("Un consommable ne tombe pas en panne : corrigez son stock.")
    }

    /// `_exiger_quantite` du serveur : ce que le type de la fiche admet.
    static func exiger(_ quantite: Int, d fiche: ObjetCommun) throws {
        guard let bornes = NatureObjet(rawValue: fiche.nature)?.quantites, !bornes.contains(quantite) else { return }
        throw invalide("La quantité va de \(bornes.lowerBound) à \(bornes.upperBound).")
    }

    /// Le 422 du serveur, servi avec sa phrase.
    private static func invalide(_ phrase: String) -> ErreurService { .refus(.init(phrase: phrase)) }
}

extension ObjetCommun {
    /// « En panne » retirerait « J'en prends » d'un stock ; lever une panne reste permis.
    mutating func noter(enPanne: Bool) throws {
        guard !enPanne || !estStock else { throw MaterielSimule.stockSansPanne }
        self.enPanne = enPanne
    }
}

extension NatureObjet {
    /// La série du repère (`_PREFIXES`) : « S » pour stock, « C » est aux clés.
    var prefixe: String {
        switch self {
        case .cle: "C"
        case .materiel: "M"
        case .consommable: "S"
        }
    }
}
#endif
