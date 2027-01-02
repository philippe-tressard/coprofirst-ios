// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.92.3 (commit b015e9afe89930935eb337998d8e8b81462a41c6), front/src/lib/pages.ts#PAGES, front/src/lib/roles.ts#ROLES_DU_DROIT, front/src/lib/roles.ts#STATUTS_DU_PROFIL (tables-clients.json).

/// Les onglets de chaque page du site, dans leur ordre, avec leur réserve (#29).
/// La règle qui en décide l'ouverture : `OngletsDuSite.ouverts` (Navigation/OngletsOuverts.swift).
enum OngletsDuSite {
    static var parPage: [String: [OngletDuSite]] {
        [
            "residence": [
                OngletDuSite(id: "fiche", libelle: Langue.texte("Fiche"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "carnet", libelle: Langue.texte("Carnet d’entretien"), reserve: .proprioOuCS, ouvertOperateur: false),
                OngletDuSite(id: "reglement", libelle: Langue.texte("Règlement"), reserve: .proprioOuCS, ouvertOperateur: false),
            ],
            "mes-demandes": [
                OngletDuSite(id: "liste", libelle: Langue.texte("Liste"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "kanban", libelle: Langue.texte("Kanban"), reserve: .nonLocataire, ouvertOperateur: false),
                OngletDuSite(id: "archives", libelle: Langue.texte("Archives"), reserve: nil, ouvertOperateur: false),
            ],
            "mon-lot": [
                OngletDuSite(id: "lots", libelle: Langue.texte("Mes lots"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "badges", libelle: Langue.texte("Mes badges d’accès (Vigik)"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "telecommandes", libelle: Langue.texte("Télécommandes de parking"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "location", libelle: Langue.texte("Gestion locative"), reserve: nil, ouvertOperateur: false, sous: ["actif", "archives"]),
                OngletDuSite(id: "fiche", libelle: Langue.texte("Ma fiche"), reserve: nil, ouvertOperateur: false),
            ],
            "prestataires": [
                OngletDuSite(id: "prestataires", libelle: Langue.texte("Prestataires"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "contrats", libelle: Langue.texte("Contrats"), reserve: nil, ouvertOperateur: false),
                OngletDuSite(id: "consommations", libelle: Langue.texte("Consommations"), reserve: nil, ouvertOperateur: false),
            ],
            "communaute": [
                OngletDuSite(id: "sondages", libelle: Langue.texte("Sondages"), reserve: .nonGestionnaire, ouvertOperateur: false),
                OngletDuSite(id: "idees", libelle: Langue.texte("Boîte à idées"), reserve: .nonGestionnaire, ouvertOperateur: false),
                OngletDuSite(id: "annonces", libelle: Langue.texte("Petites annonces"), reserve: .nonGestionnaire, ouvertOperateur: false),
                OngletDuSite(id: "avis", libelle: Langue.texte("Avis"), reserve: nil, ouvertOperateur: false),
            ],
            "espace-cs": [
                OngletDuSite(id: "validations", libelle: Langue.texte("Comptes & accès"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("À traiter")),
                OngletDuSite(id: "courriels", libelle: Langue.texte("Courriels dossiers"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("À traiter")),
                OngletDuSite(id: "fiches", libelle: Langue.texte("Fiches"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Lots & occupants")),
                OngletDuSite(id: "baux", libelle: Langue.texte("Baux"), reserve: nil, ouvertOperateur: false, sous: ["actif", "archives"], rubrique: Langue.texte("Lots & occupants")),
                OngletDuSite(id: "plan-lots", libelle: Langue.texte("Plan des lots"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Lots & occupants")),
                OngletDuSite(id: "badges", libelle: Langue.texte("Badges & télécommandes"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Accès & matériel")),
                OngletDuSite(id: "materiel", libelle: Langue.texte("Matériel & clés"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Accès & matériel")),
                OngletDuSite(id: "reporting", libelle: Langue.texte("Reporting"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Conseil")),
                OngletDuSite(id: "annonces-hall", libelle: Langue.texte("Annonces Hall"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Conseil")),
                OngletDuSite(id: "annuaire", libelle: Langue.texte("Annuaire CS & Syndic"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Conseil")),
            ],
            "admin": [
                OngletDuSite(id: "a_traiter", libelle: Langue.texte("À traiter"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Personnes")),
                OngletDuSite(id: "utilisateurs", libelle: Langue.texte("Utilisateurs"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Personnes")),
                OngletDuSite(id: "audit_lots", libelle: Langue.texte("Audit lots"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Personnes")),
                OngletDuSite(id: "telemetry", libelle: Langue.texte("Télémétrie"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Personnes")),
                OngletDuSite(id: "imports", libelle: Langue.texte("Imports"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Imports")),
                OngletDuSite(id: "copropriete", libelle: Langue.texte("Identité"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "perimetres", libelle: Langue.texte("Périmètres"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "equipements", libelle: Langue.texte("Équipements"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "lots", libelle: Langue.texte("Lots"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "badges", libelle: Langue.texte("Badges et télécommandes"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "fonctionnement", libelle: Langue.texte("Fonctionnement"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "legal", libelle: Langue.texte("Pages légales"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Copropriété")),
                OngletDuSite(id: "services", libelle: Langue.texte("Services"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Services")),
                OngletDuSite(id: "smtp", libelle: Langue.texte("Courriel"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Services")),
                OngletDuSite(id: "whatsapp", libelle: Langue.texte("WhatsApp"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Services")),
                OngletDuSite(id: "ia", libelle: Langue.texte("Assistant IA"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Services")),
                OngletDuSite(id: "pages", libelle: Langue.texte("Menu et pages"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Présentation")),
                OngletDuSite(id: "connexion", libelle: Langue.texte("Connexion et pied de page"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Présentation")),
                OngletDuSite(id: "emails", libelle: Langue.texte("Modèles e-mail"), reserve: nil, ouvertOperateur: false, rubrique: Langue.texte("Présentation")),
                OngletDuSite(id: "installation", libelle: Langue.texte("Installation"), reserve: .operateur, ouvertOperateur: true, rubrique: Langue.texte("Exploitation")),
                OngletDuSite(id: "maintenance", libelle: Langue.texte("Maintenance"), reserve: nil, ouvertOperateur: true, rubrique: Langue.texte("Exploitation")),
                OngletDuSite(id: "installations", libelle: Langue.texte("Installations"), reserve: .operateur, ouvertOperateur: true, rubrique: Langue.texte("Exploitation")),
            ],
        ]
    }

    /// Les pages de l'administration : un non-administrateur n'y ouvre que les onglets
    /// `ouvertOperateur`, s'il est opérateur.
    static let pagesReserveesAdmin: Set<String> = ["admin"]

    /// Qui porte chaque droit : rôles (`ROLES_DU_DROIT`, que lit `aRole` de `stores/auth.ts`),
    /// statuts (`STATUTS_DU_PROFIL` de `roles.ts`). Le modérateur n'y est pas : il est servi
    /// (`est_moderateur`) ; `isProprioOuCS` = un de `rolesProprietaire`, ou modérateur.
    static let rolesAdministrateur: Set<String> = ["admin"]
    static let rolesOperateur: Set<String> = ["operateur"]
    static let rolesProprietaire: Set<String> = ["propriétaire"]  // langue : code servi, pas un texte
    static let statutsLocataire: Set<String> = ["locataire"]
    static let statutsGestionnaire: Set<String> = ["syndic", "mandataire"]
}
