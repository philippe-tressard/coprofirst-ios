// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher), front/src/lib/annuaire.ts#CIVILITES, front/src/lib/liens-lot.ts#TYPES_LIEN (tables-clients.json).
// swiftlint:disable line_length

/// Ce que le site écrit de l'Espace conseil syndical et que le contrat ne sert pas.
enum TablesEspaceCS {
    /// Le descriptif de chaque onglet de la page `espace-cs` (texte du site).
    static var descriptifs: [String: String] {
        [
            "validations": Langue.texte("Comptes en attente, demandes d'accès et validations à traiter."),
            "badges": Langue.texte("Tous les badges Vigik et télécommandes de la copropriété, avec leur porteur et leur lot, à tenir à jour et à exporter. Le fichier du syndic s’importe depuis l’administration (Admin › Imports)."),
            "materiel": Langue.texte("Où est chaque clé et chaque matériel de la copropriété, et qui l’a en main : prendre, rendre ou confier en un appui, depuis la liste ou le QR code de l’étiquette."),
            "reporting": Langue.texte("Synthèses et indicateurs du conseil syndical, de l’état des dossiers ouverts aux échéances des contrats — à consulter ou à exporter."),
            "annonces-hall": Langue.texte("Créez une annonce à afficher dans le hall des bâtiments : PDF à la charte de la résidence, envoyé par mail aux membres du CS concernés, puis conservé dans l'historique."),
            "annuaire": Langue.texte("Coordonnées des membres du CS et du syndic."),
            "courriels": Langue.texte("Ce que le site a fait de chaque message reçu à l'adresse des dossiers — réponses du syndic, fils transférés par le conseil : ajouté à un dossier, refusé ou ignoré, et pourquoi. Un message refusé se corrige puis se transfère de nouveau."),
            "fiches": Langue.texte("La fiche complète d'une personne ou d'un lot : identité, lots, baux, mandats, badges, dossiers, participation — et ce qui reste à vérifier. La recherche combine ses filtres : bâtiment, étage, nature du lot, lien, bail, badge."),
            "baux": Langue.texte("Tous les baux de la résidence, actifs et terminés : enregistrer un nouvel arrivant, corriger un locataire, ses accès, la fin d’un bail."),
            "plan-lots": Langue.texte("Où se trouve chaque lot : le plan à l’échelle de chaque étage dessiné par l’administration, et la coupe — les bâtiments étage par étage, les places et les caves groupées par l’ascenseur ou l’escalier qui y mène."),
        ]
    }
    /// L'adresse de chaque onglet sur le site, sous celle de la résidence.
    static let routes: [String: String] = [
        "validations": "/espace-cs",
        "badges": "/espace-cs/badges",
        "materiel": "/espace-cs/materiel",
        "reporting": "/espace-cs/reporting",
        "annonces-hall": "/espace-cs/annonces-hall",
        "annuaire": "/espace-cs/annuaire",
        "courriels": "/espace-cs/courriels",
        "fiches": "/espace-cs/fiches",
        "baux": "/espace-cs/baux",
        "plan-lots": "/espace-cs/plan-lots",
    ]
    /// Les civilités d'une fiche de l'annuaire, dans l'ordre du site (`CIVILITES`).
    static let civilites: [String] = ["Mme", "Mlle", "Mr"]  // langue : valeur enregistrée de la fiche, pas un texte
    /// Le libellé de chaque lien d'une personne à un lot, par son code (`TYPES_LIEN`).
    static var liens: [String: String] {
        [
            "propriétaire": Langue.texte("Copropriétaire résident"),  // langue : code servi, pas un texte
            "bailleur": Langue.texte("Copropriétaire bailleur"),
            "locataire": Langue.texte("Locataire"),
            "mandataire": Langue.texte("Mandataire (gestion)"),
        ]
    }
}
// swiftlint:enable line_length
