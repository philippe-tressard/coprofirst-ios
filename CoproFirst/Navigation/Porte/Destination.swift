// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Où mène un lien (#18) ou le toucher d'une notification (#17) : une résidence, par
/// son adresse, et un écran. **Une seule porte** l'ouvre, `Parcours.suivre(_:)` — ni le
/// lien ni la notification ne naviguent eux-mêmes.
struct Destination: Hashable, Sendable {
    /// L'adresse de la résidence, réduite à `https://<hôte>` (`AdresseInstallation`).
    var adresse: URL
    var ecran: Ecran

    enum Ecran: Hashable, Sendable {
        /// La résidence, à son premier écran (le fil).
        case accueil
        /// Une page du menu, par son identifiant (`pages.ts`, `PagesParDefaut`) ; `onglet` : celui
        /// sur lequel ouvrir une page à onglets (`espace-cs` › `baux`, #750), que `CadreAOnglets`
        /// honore — un onglet que le compte n'a pas laisse le premier ; `sous` : son sous-onglet
        /// (`baux` › `archives`, #872) ; `fiche` : celle que l'onglet déplie (l'étiquette d'une clé, #926).
        case page(String, onglet: String? = nil, sous: String? = nil, fiche: Int? = nil)
        /// Une affaire ; `message` : celui qu'un lien vise (`#msg-45`) — lu, pas encore
        /// montré (le détail ne défile pas jusqu'à un message).
        case affaire(id: Int, message: Int?)
        /// Un élément du fil, par sa clé `type:id` (`ElementDuFil.id`, `cleFluxItem` du
        /// site) : il s'ouvre depuis le fil, comme au toucher de sa carte (#17).
        case element(String)
        /// La cloche : la liste des alertes, lue par GET /notifications. Une notification
        /// push ne dit rien de plus — ni quelle alerte, ni de quoi (spec push §5, #17).
        case notifications
        /// L'écran de connexion de la résidence.
        case connexion
        /// Une page que l'app ne porte pas (lien à jeton : vérifier une adresse,
        /// choisir un mot de passe) : elle s'ouvre dans Safari, DANS l'app — jamais par
        /// `openURL`, qui renverrait le lien à l'app elle-même.
        case navigateur(URL)
    }
}

/// Une page du site montrée dans Safari, au-dessus de l'app (`SiteDansLApp`).
struct PageWeb: Identifiable, Hashable, Sendable {
    let url: URL
    var id: URL { url }
}

/// Ce que la porte retient entre deux écrans — un seul état, lu par la racine,
/// l'espace de la résidence et l'écran des affaires.
struct EtatPorte: Equatable {
    /// Le lien vers une résidence qu'il faut d'abord ouvrir (Face ID ou mot de passe) :
    /// son écran suit l'ouverture (`Parcours.ouvrir`).
    var enAttente: Destination?
    /// L'affaire que l'onglet des affaires poussera dans sa pile (`AffairesView`).
    var affaireDansLOnglet: Int?
    /// L'affaire montrée en feuille, quand l'onglet des affaires n'est pas dans la barre.
    var affaireEnFeuille: AffaireEnFeuille?
    var pageWeb: PageWeb?
    /// Ce qu'ouvre l'alerte touchée dans la cloche, une fois sa feuille refermée (#809).
    var apresLaCloche: Destination?
    /// L'onglet demandé d'une page, jusqu'à ce que son cadre l'ouvre (`CadreAOnglets`, #750).
    var ongletVise: OngletVise?
    /// La fiche à déplier dans l'onglet demandé, jusqu'à ce qu'il la prenne (« Matériel & clés », #926).
    var ficheVisee: Int?
    /// L'écran d'une page que le compte n'a pas, tant qu'il n'est pas LU depuis l'ouverture : gardés, ses droits
    /// manquent ou datent (#926).
    var attendLeCompte: Destination?
    /// Le lot à montrer sur le plan des lots, jusqu'à ce que l'onglet le prenne (`?lot=` du site, #747).
    var lotDuPlan: Int?
    /// Le bail à préparer depuis la fiche d'une personne, jusqu'à ce que l'onglet Baux le prenne (#837).
    var bailAPreparer: BailAPreparer?
}

/// Un onglet du site, la page qui le porte, et son sous-onglet s'il en a : `espace-cs` › `baux` ›
/// `archives`. Un seul objet : un onglet refusé emporte son sous-onglet, qui ne s'ouvre pas plus tard.
struct OngletVise: Hashable, Sendable {
    let page: String
    private(set) var onglet: String
    var sous: String?

    /// L'onglet que choisit la barre : un AUTRE onglet s'ouvre sur son premier sous-onglet.
    var choisi: String {
        get { onglet }
        set { if newValue != onglet { (onglet, sous) = (newValue, nil) } }
    }
}

struct AffaireEnFeuille: Identifiable, Hashable, Sendable {
    let id: Int
}
