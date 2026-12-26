// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Quel niveau dessiné s'ouvre (`PlanNiveaux.svelte`) : un bâtiment, puis un de ses étages ou un sous-sol
/// commun ; une recherche y mène.
struct NiveauxDuPlan: Sendable {
    let niveaux: [NiveauResume]

    struct Choix: Equatable, Sendable {
        var batiment: String
        var niveau: Int
        /// Le contour de la résidence, à la place d'un niveau.
        var residence = false
    }

    /// Les bâtiments dessinés ; « Commun » n'en est un que s'il n'y en a pas d'autre.
    var batiments: [String] {
        let propres = niveaux.filter { $0.batimentId != nil }
        var noms: [String] = []
        for nom in (propres.isEmpty ? niveaux : propres).map(\.batiment) where !noms.contains(nom) {
            noms.append(nom)
        }
        return noms
    }

    /// Les niveaux d'un bâtiment et les sous-sols communs, du plus bas au plus haut.
    func etages(de batiment: String) -> [NiveauResume] {
        niveaux.filter { $0.batiment == batiment || $0.batimentId == nil }.sorted { $0.etage < $1.etage }
    }

    /// Par où un bâtiment s'ouvre : son rez-de-chaussée, sinon son niveau le plus proche du sol.
    private func depart(de batiment: String) -> NiveauResume? {
        etages(de: batiment).min { abs($0.etage) < abs($1.etage) }
    }

    /// Les lots qui mènent le plan : ceux que la recherche trouve, sinon le lot désigné depuis sa fiche.
    static func aSuivre(trouves: Set<Int>, designe: Int?) -> Set<Int> {
        trouves.isEmpty ? Set([designe].compactMap { $0 }) : trouves
    }

    /// Ce qui s'ouvre quand ces lots sont désignés : le niveau affiché s'il en porte un, sinon le premier qui
    /// en porte ; rien à désigner et rien d'ouvert, le premier bâtiment.
    func suivre(_ allumes: Set<Int>, depuis actuel: Choix?) -> Choix? {
        let porte = { (niveau: NiveauResume) in !allumes.isDisjoint(with: niveau.lots) }
        let ouvert = niveaux.first { $0.id == actuel?.niveau }
        if let cible = ouvert.flatMap({ porte($0) ? $0 : nil }) ?? niveaux.first(where: porte) {
            return ouvrir(cible, depuis: actuel)
        }
        if let actuel, niveaux.contains(where: { $0.id == actuel.niveau }) { return actuel }
        return batiments.first.flatMap(depart).map { ouvrir($0, depuis: nil) }
    }

    func ouvrir(_ niveau: NiveauResume, depuis actuel: Choix?) -> Choix {
        var batiment = niveau.batiment
        if niveau.batimentId == nil {
            batiment = actuel.map(\.batiment).flatMap { batiments.contains($0) ? $0 : nil }
                ?? batiments.first ?? niveau.batiment
        }
        return Choix(batiment: batiment, niveau: niveau.id)
    }

    /// Un autre bâtiment s'ouvre au même étage s'il en a un, sinon à son rez-de-chaussée.
    func changer(pour batiment: String, depuis actuel: Choix) -> Choix {
        let siens = etages(de: batiment)
        let etage = niveaux.first { $0.id == actuel.niveau }?.etage
        let retenu = siens.first { $0.id == actuel.niveau } ?? siens.first { $0.etage == etage }
            ?? depart(de: batiment)
        return Choix(batiment: batiment, niveau: retenu?.id ?? actuel.niveau)
    }
}
