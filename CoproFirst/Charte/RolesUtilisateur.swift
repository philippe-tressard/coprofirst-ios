// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v3.135.0 (commit b5acee75545bc897cfed675ffe2ed1a434282c14), front/src/lib/roles.ts#ATTRIBUTS_ROLE, front/src/lib/roles.ts#ATTRIBUTS_STATUT, front/src/lib/roles.ts#LIBELLES_HERITES, front/src/lib/roles.ts#ROLES_MIS_EN_AVANT (tables-clients.json).

/// Les libellés des rôles et statuts d'un utilisateur, comme le site les écrit.
enum RolesUtilisateur {
    static var libellesRole: [String: String] {
        [
            "résident": Langue.texte("Résident"),  // langue : code servi, pas un texte
            "propriétaire": Langue.texte("Propriétaire"),  // langue : code servi, pas un texte
            "conseil_syndical": Langue.texte("Conseil syndical"),
            "admin": Langue.texte("Admin"),
            "externe": Langue.texte("Externe"),
            "operateur": Langue.texte("Opérateur"),
        ]
    }
    static var libellesStatut: [String: String] {
        [
            "copropriétaire_résident": Langue.texte("Copropriétaire résident"),  // langue : code servi, pas un texte
            "copropriétaire_bailleur": Langue.texte("Copropriétaire bailleur"),  // langue : code servi, pas un texte
            "locataire": Langue.texte("Locataire"),
            "syndic": Langue.texte("Syndic"),
            "mandataire": Langue.texte("Mandataire"),
            "aidant": Langue.texte("Aidant (proche)"),
            "admin_technique": Langue.texte("Compte technique"),
        ]
    }
    static var libellesHerites: [String: String] {
        [
            "bailleur": Langue.texte("Copropriétaire bailleur"),
        ]
    }
    /// Les rôles que l'en-tête de l'accueil ajoute au statut, dans cet ordre.
    static let misEnAvant: [String] = ["conseil_syndical", "admin"]
}
