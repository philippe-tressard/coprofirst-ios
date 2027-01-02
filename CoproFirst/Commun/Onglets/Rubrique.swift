// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Une rubrique d'une page à onglets (#905, coprofirst#4363) : le `groupe` que le site donne à des onglets qui se
/// suivent (`BarreOnglets.svelte`). Un onglet sans rubrique — « Sur le site », que l'app ajoute — tient lieu de
/// rubrique à lui seul.
struct Rubrique: Hashable, Identifiable {
    let nom: String
    let onglets: [OngletDuSite]

    /// Les identifiants de ses onglets : le même d'une langue à l'autre, et un essai y retrouve la rubrique d'un onglet.
    var id: String { onglets.map(\.id).joined(separator: ".") }

    /// Ses onglets se montrent dessous ; la rangée d'un onglet qui EST la rubrique redirait son nom.
    var deplie: Bool { onglets.contains { $0.rubrique != nil } }

    /// Les rubriques d'une barre, dans l'ordre du site ; aucune si la page n'en a pas, ou n'en ouvre qu'une à ce
    /// compte — la barre garde alors sa seule rangée.
    static func de(_ barre: [OngletDuSite]) -> [Rubrique] {
        guard barre.contains(where: { $0.rubrique != nil }) else { return [] }
        var rubriques: [Rubrique] = []
        for onglet in barre {
            if let nom = onglet.rubrique, let derniere = rubriques.last, derniere.deplie, derniere.nom == nom {
                rubriques[rubriques.count - 1] = Rubrique(nom: nom, onglets: derniere.onglets + [onglet])
            } else {
                rubriques.append(Rubrique(nom: onglet.rubrique ?? onglet.libelle, onglets: [onglet]))
            }
        }
        return rubriques.count > 1 ? rubriques : []
    }

    /// L'onglet à ouvrir quand `demande` n'est pas dans la barre : le premier ouvert de SA rubrique au site
    /// (`page`, tous ses onglets), sinon le premier de la barre — un onglet demandé à une installation qui ne
    /// le sert pas ramène au premier de sa rubrique, pas en tête de page.
    static func repli(de demande: String?, dans barre: [OngletDuSite], page: [OngletDuSite]) -> OngletDuSite? {
        let rubrique = page.first { $0.id == demande }?.rubrique
        return barre.first { rubrique != nil && $0.rubrique == rubrique } ?? barre.first
    }
}
