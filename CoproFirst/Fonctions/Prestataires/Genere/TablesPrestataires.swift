// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher), front/src/lib/prestataires.ts#TYPES_PRESTATAIRE, front/src/lib/prestataires.ts#FILTRES_CONTRAT (tables-clients.json).

/// Ce que le site écrit de « Prestataires » et que le contrat ne sert pas.
enum TablesPrestataires {
    /// Le descriptif de chaque onglet de la page `prestataires` (texte du site, parfois HTML).
    static var descriptifs: [String: String] {
        [
            "prestataires": Langue.texte("Intervenants et contrats d'entretien de la résidence."),
            "contrats": Langue.texte("Contrats d'entretien en cours, leur échéance et leurs documents."),
            "consommations": Langue.texte("Suivi des relevés de compteurs et abonnements de la résidence."),
        ]
    }
    /// Les catégories de prestataires, dans l'ordre du site (`TYPES_PRESTATAIRE`).
    static var types: [TypePrestataire] {
        [
            TypePrestataire(
                code: "maintenance_depannage",
                libelle: Langue.texte("🔧 Maintenance & dépannage"),
                description: Langue.texte("Entretien, réparations")),
            TypePrestataire(
                code: "travaux",
                libelle: Langue.texte("🏗️ Travaux"),
                description: Langue.texte("Interventions importantes")),
            TypePrestataire(
                code: "reglementaire",
                libelle: Langue.texte("📋 Réglementaire"),
                description: Langue.texte("Contrôles obligatoires")),
            TypePrestataire(
                code: "etudes_expertise",
                libelle: Langue.texte("📐 Études & expertise"),
                description: Langue.texte("Diagnostics, maîtrise d’œuvre")),
            TypePrestataire(
                code: "gestion",
                libelle: Langue.texte("🏢 Gestion"),
                description: Langue.texte("Syndic, gestion locative")),
        ]
    }
    /// Le filtre « Contrat » (`FILTRES_CONTRAT`).
    static var filtresContrat: [(code: String, libelle: String)] {
        [
            ("sous_contrat", Langue.texte("📄 Sous contrat")),
            ("sans_contrat", Langue.texte("Sans contrat")),
        ]
    }
}
