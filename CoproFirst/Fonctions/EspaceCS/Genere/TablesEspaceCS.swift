// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/pages.ts#PAGES, front/src/lib/annuaire.ts#CIVILITES (tables-clients.json).
// swiftlint:disable line_length

/// Ce que le site écrit de l'Espace conseil syndical et que le contrat ne sert pas.
enum TablesEspaceCS {
    /// Le descriptif de chaque onglet de la page `espace-cs` (texte du site).
    static var descriptifs: [String: String] {
        [
            "validations": Langue.texte("Comptes en attente, demandes d'accès et validations à traiter."),
            "badges": Langue.texte("Tous les badges Vigik et télécommandes de la copropriété, avec leur porteur et leur lot, à tenir à jour et à exporter. Le fichier du syndic s’importe depuis l’administration (Admin › Imports)."),
            "reporting": Langue.texte("Synthèses et indicateurs du conseil syndical, de l’état des affaires ouvertes aux échéances des contrats — à consulter ou à exporter."),
            "annonces-hall": Langue.texte("Créez une annonce à afficher dans le hall des bâtiments : PDF à la charte de la résidence, envoyé par mail aux membres du CS concernés, puis conservé dans l'historique."),
            "annuaire": Langue.texte("Coordonnées des membres du CS et du syndic."),
            "courriels": Langue.texte("Ce que le site a fait de chaque message reçu à l'adresse des affaires — réponses du syndic, fils transférés par le conseil : ajouté à une affaire, refusé ou ignoré, et pourquoi. Un message refusé se corrige puis se transfère de nouveau."),
        ]
    }
    /// Les civilités d'une fiche de l'annuaire, dans l'ordre du site (`CIVILITES`).
    static let civilites: [String] = ["Mme", "Mlle", "Mr"]  // langue : valeur enregistrée de la fiche, pas un texte
}
// swiftlint:enable line_length
