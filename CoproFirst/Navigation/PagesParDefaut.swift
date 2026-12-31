// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher) et front/src/lib/flux.ts#TITRE_FIL (tables-clients.json).

/// Les pages de navigation du site, dans l'ordre par défaut ; `pages_order` le remplace.
enum PagesParDefaut {
    static var toutes: [PageDeNavigation] {
        [
            PageDeNavigation(id: "tableau-de-bord", route: "/tableau-de-bord", libelle: Langue.texte("Accueil"), titre: Langue.texte("Tableau de bord"), icone: "layout-dashboard", acces: "tous"),
            PageDeNavigation(id: "residence", route: "/residence", libelle: Langue.texte("Résidence"), titre: Langue.texte("Ma résidence"), icone: "building-2", acces: "tous"),
            PageDeNavigation(id: "mes-demandes", route: "/tickets", libelle: Langue.texte("Dossiers"), titre: Langue.texte("Mes dossiers"), icone: "message-square-text", acces: "tous"),
            PageDeNavigation(id: "mon-lot", route: "/mon-lot", libelle: Langue.texte("Mes lots & accès"), titre: Langue.texte("Mes lots & accès"), icone: "key-round", acces: "tous"),
            PageDeNavigation(id: "annuaire", route: "/annuaire", libelle: Langue.texte("Annuaire"), titre: Langue.texte("Annuaire"), icone: "users", acces: "tous"),
            PageDeNavigation(id: "prestataires", route: "/prestataires", libelle: Langue.texte("Prestataires"), titre: Langue.texte("Prestataires"), icone: "hard-hat", acces: "cs"),
            PageDeNavigation(id: "communaute", route: "/sondages", libelle: Langue.texte("Communauté"), titre: Langue.texte("Communauté"), icone: "users-round", acces: "resident"),
            PageDeNavigation(id: "faq", route: "/faq", libelle: Langue.texte("FAQ"), titre: Langue.texte("FAQ"), icone: "help-circle", acces: "tous"),
            PageDeNavigation(id: "espace-cs", route: "/espace-cs", libelle: Langue.texte("Espace CS"), titre: Langue.texte("Espace Conseil Syndical (CS)"), icone: "shield-half", acces: "cs"),
            PageDeNavigation(id: "admin", route: "/admin", libelle: Langue.texte("Admin"), titre: Langue.texte("Paramétrage"), icone: "sliders-horizontal", acces: "admin"),
            PageDeNavigation(id: "delegations", route: "/delegations", libelle: Langue.texte("Délégations"), titre: Langue.texte("Délégations aidant"), icone: "heart-handshake", acces: "cs-ou-aidant"),
        ]
    }
    /// Le titre de la section du tableau de bord que le fil de l'app reprend (`.titre-fil`).
    static var titreDuFil: String { Langue.texte("Fil d'activité") }
}
