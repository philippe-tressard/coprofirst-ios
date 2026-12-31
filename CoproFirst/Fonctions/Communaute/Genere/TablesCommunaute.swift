// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), front/src/lib/pages.ts#PAGES (de v4.79.0, au-dessus du plancher), front/src/lib/idees.ts#STATUTS_IDEE, front/src/lib/annonces.ts#TYPES_ANNONCE, front/src/lib/annonces.ts#CATEGORIES_ANNONCE, front/src/lib/annonces.ts#TRIS_ANNONCE, front/src/lib/annonces.ts#STATUTS_ANNONCE, front/src/lib/annonces.ts#TEINTE_STATUT_ANNONCE (tables-clients.json) ; api/app/utils/avis.py#NOTE_MIN, api/app/utils/avis.py#NOTE_MAX, api/app/utils/avis.py#NOTE_REMARQUE, api/app/utils/avis.py#NOTE_PUBLIABLE (constantes-clients.json).

/// Ce que le site écrit de la Communauté et que le contrat ne sert pas.
enum TablesCommunaute {
    /// Les états d'une idée, dans l'ordre du cycle de vie (`STATUTS_IDEE`).
    static var statutsIdee: [EntreeStatut] {
        [
            EntreeStatut(code: "ouverte", libelle: Langue.texte("💡 Ouverte"), pastille: "badge-blue"),
            EntreeStatut(code: "retenue", libelle: Langue.texte("✅ Retenue"), pastille: "badge-green"),
            EntreeStatut(code: "realisee", libelle: Langue.texte("🎉 Réalisée"), pastille: "badge-purple"),
            EntreeStatut(code: "rejetee", libelle: Langue.texte("❌ Rejetée"), pastille: "badge-gray"),
        ]
    }
    /// Les types d'annonce (`TYPES_ANNONCE`).
    static var typesAnnonce: [(code: String, libelle: String)] {
        [
            ("vente", Langue.texte("🏷️ Vente")),
            ("don", Langue.texte("🎁 Don")),
            ("recherche", Langue.texte("🔍 Recherche")),
        ]
    }
    /// Les catégories d'annonce (`CATEGORIES_ANNONCE`).
    static var categoriesAnnonce: [(code: String, libelle: String)] {
        [
            ("appartement", Langue.texte("🏠 Appartement")),
            ("parking_cave", Langue.texte("🅿️ Parking / Cave")),
            ("mobilier", Langue.texte("🛋️ Mobilier")),
            ("electromenager", Langue.texte("🫙 Électroménager")),
            ("high_tech", Langue.texte("💻 High-tech")),
            ("vehicule", Langue.texte("🚗 Véhicule")),
            ("vetements", Langue.texte("👗 Vêtements")),
            ("services", Langue.texte("🛠️ Services")),
            ("divers", Langue.texte("📦 Divers")),
        ]
    }
    /// Les tris des annonces (`TRIS_ANNONCE`).
    static var trisAnnonce: [(code: String, libelle: String)] {
        [
            ("recent", Langue.texte("Plus récentes")),
            ("prix_asc", Langue.texte("Prix croissant")),
            ("prix_desc", Langue.texte("Prix décroissant")),
        ]
    }
    /// Les états d'une annonce et leur teinte (`STATUTS_ANNONCE`, `TEINTE_STATUT_ANNONCE`).
    static var statutsAnnonce: [EntreeStatut] {
        [
            EntreeStatut(code: "en_cours", libelle: Langue.texte("En cours"), pastille: "badge-green"),
            EntreeStatut(code: "reserve", libelle: Langue.texte("Réservé"), pastille: "badge-orange"),
            EntreeStatut(code: "vendu", libelle: Langue.texte("Vendu"), pastille: "badge-blue"),
            EntreeStatut(code: "donne", libelle: Langue.texte("Donné"), pastille: "badge-blue"),
            EntreeStatut(code: "annule", libelle: Langue.texte("Annulé"), pastille: "badge-gray"),
        ]
    }
    /// La note d'un avis et ses seuils — la règle du SERVEUR (`utils/avis.py`) :
    /// sous `noteRemarque`, ce qui a manqué ; à partir de `notePubliable`, l'accord de diffusion.
    static let noteMin = 1
    static let noteMax = 5
    static let noteRemarque = 3
    static let notePubliable = 4
    /// Le descriptif de chaque onglet de la page `communaute` (texte du site, parfois HTML).
    static var descriptifs: [String: String] {
        [
            "sondages": Langue.texte("Participez aux votes et consultations de la copropriété."),
            "idees": Langue.texte("Proposez et soutenez des idées pour améliorer la vie en résidence."),
            "annonces": Langue.texte("Achetez, vendez ou donnez des objets entre résidents."),
            "avis": Langue.texte("Votre avis sur l’application : ce qui vous aide, ce qui vous manque."),
        ]
    }
}
