// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'Espace conseil syndical (page `espace-cs` du site, #15) : le cadre commun des pages
/// à onglets (`CadreAOnglets`) et la table de ses onglets (`OngletsEspaceCS`).
///
/// Réservé au conseil et à l'administration : la barre ne l'offre qu'à eux
/// (`PagesOuvertes`), et l'écran le redit s'il est atteint autrement — le serveur, lui,
/// refuse chaque route à qui n'en est pas.
struct EspaceCSView: View {
    let contexte: ContexteDeMenu

    init(contexte: ContexteDeMenu) { self.contexte = contexte }

    var body: some View {
        // Le libellé du menu (« Espace CS »), et non le titre de la page (« Espace Conseil
        // Syndical (CS) ») : un grand titre ne passe pas à la ligne, il se tronquerait.
        // Écart de rendu assumé avec le site (standards/11 §14) ; le descriptif dit le reste.
        CadreAOnglets(contexte: contexte, page: Self.page)
    }

    /// Ce que la page déclare au cadre : ses onglets, leurs descriptifs, et ceux qu'une porte garde.
    static var page: PageAOnglets {
        PageAOnglets(
            id: "espace-cs", ecrans: OngletsEspaceCS.ecrans, descriptifs: descriptifs,
            reserve: TextesEspaceCS.reserve, portes: OngletsEspaceCS.portes)
    }

    /// Les descriptifs du site, moins ceux qui promettent un geste que l'app laisse au site
    /// (`DescriptifsRelus`, #402). Calculés dans la langue appliquée (#540), et lus hors de
    /// l'acteur principal par les tests.
    nonisolated static var descriptifs: [String: String] {
        DescriptifsRelus.affiches(TablesEspaceCS.descriptifs, page: "espace-cs")
    }
}

extension EspaceCSView: EcranDeMenu {}

/// Les mots du cadre et ce que les onglets partagent.
enum TextesEspaceCS {
    static var reserve: String { Langue.texte("Cet espace est réservé au conseil syndical.") }
    static var approuver: String { Langue.texte("Approuver") }
    static var rejeter: String { Langue.texte("Rejeter") }
    static var modifier: String { Langue.texte("Modifier") }
    static var supprimer: String { Langue.texte("Supprimer") }
    static var annuler: String { Langue.texte("Annuler") }
}
