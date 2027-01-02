// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un écran natif qu'un menu du site ouvre : il se construit depuis son contexte.
///
/// Chaque fonctionnalité (`CoproFirst/Fonctions/<Menu>/`) rend son écran conforme,
/// dans son propre dossier, puis s'inscrit dans `RegistreDesMenus` en une ligne.
@MainActor
protocol EcranDeMenu: View {
    init(contexte: ContexteDeMenu)
}

/// Ce qu'un écran de menu reçoit : sa page (titre, pictogramme, libellé réglés par
/// l'administration), la résidence ouverte et la pile de navigation de son onglet.
struct ContexteDeMenu {
    let page: PageDeNavigation
    let installation: Installation
    let chemin: Binding<NavigationPath>
}

/// Le registre des menus : l'identifiant d'une page du site (`pages.ts`) → son écran.
///
/// ⚠️ UNE LIGNE PAR MENU, séparée des autres par une ligne vide : quatre sessions
/// parallèles y ajoutent chacune la leur sans conflit de fusion. Une page absente
/// d'ici s'affiche « Bientôt ». `scripts/verifier-parite.py` lit ces lignes : une
/// page dite « fait » dans `Parite/PARITE.md` doit y être, et rien n'y entre que le
/// site réserve à lui-même. Format lu : `"<id>": <Vue>.self,`.
@MainActor
enum RegistreDesMenus {
    static let ecrans: [String: any EcranDeMenu.Type] = [
        "tableau-de-bord": FilView.self,

        "mes-demandes": AffairesView.self,

        "residence": ResidenceView.self,
        "annuaire": AnnuaireView.self,

        "mon-lot": AccesView.self,
        "prestataires": PrestatairesView.self,

        "communaute": CommunauteView.self,

        "faq": FAQView.self,

        "profil": ProfilView.self,

        "notifications": NotificationsView.self,

        "espace-cs": EspaceCSView.self,

        "delegations": DelegationsView.self,

        "admin": AdminView.self,
    ]

    /// L'écran natif de la page, ou « Bientôt » tant qu'aucun n'est inscrit. Un écran
    /// natif se note comme la page du site qu'il porte (`pageVue`, coprofirst#2726) ;
    /// « Bientôt » ne montre rien de la page, il ne se note pas. L'installation suspendue
    /// se dit sous la barre de chacune (`.bandeauInstallation()`, #262).
    static func ecran(_ contexte: ContexteDeMenu) -> AnyView {
        guard let type = ecrans[contexte.page.id] else {
            return AnyView(Bientot(page: contexte.page, installation: contexte.installation).bandeauInstallation())
        }
        return habiller(AnyView(type.init(contexte: contexte)), contexte)
    }

    /// Ce que toute page reçoit du registre, quel que soit son écran — dont ce qu'elle garde
    /// hors ligne des fichiers qu'on y ouvre (#952).
    static func habiller(_ ecran: AnyView, _ contexte: ContexteDeMenu) -> AnyView {
        AnyView(
            ecran.pageVue(contexte.page.route).bandeauInstallation()
                .environment(\.gardeHorsLigne, GardeHorsLigne.garde(contexte.page)))
    }
}

/// Une page du site que l'app ne porte pas encore : elle le dit, sans écran vide.
struct Bientot: View {
    let page: PageDeNavigation
    let installation: Installation

    var body: some View {
        ContentUnavailableView(
            "Bientôt", systemImage: Pictogrammes.symbole(page.icone),
            description: Text(TextesOnglets.bientot(page.titre))
        )
        .fondDePage()
        .navigationTitle(page.titre)
        .titreDeMenu()
        .toolbar { PastilleOuSuisJe(installation: installation, cloche: true) }
    }
}
