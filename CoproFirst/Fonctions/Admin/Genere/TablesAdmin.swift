// GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.
// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
//
// swift-format-ignore-file
// Source : philippe-tressard/coprofirst v4.82.4 (commit 272592d2724c1f37bb50fbfcb8b7cffdd488d48a), front/src/lib/pages.ts#PAGES, front/src/lib/taches.ts#LIBELLE_TACHE, front/src/lib/taches.ts#STATUTS_TACHE, front/src/lib/roles.ts#ATTRIBUTS_ROLE, front/src/lib/roles.ts#ATTRIBUTS_STATUT (tables-clients.json).
// swiftlint:disable line_length

/// Ce que le site écrit du Paramétrage et que le contrat ne sert pas.
enum TablesAdmin {
    /// Le descriptif de chaque onglet de la page `admin` (texte du site).
    static var descriptifs: [String: String] {
        [
            "a_traiter": Langue.texte("Ce qui attend un geste de l'administrateur : chaque demande en attente, rangée dans sa file."),
            "utilisateurs": Langue.texte("Tous les comptes : statut, bâtiment, rôles, modification et suppression."),
            "audit_lots": Langue.texte("Les associations entre comptes et lots, pour repérer et retirer les affectations erronées."),
            "telemetry": Langue.texte("Statistiques d'utilisation : qui utilise quoi, et quand — par jour, sur 30 jours, sur 12 mois ou par année."),
            "imports": Langue.texte("Charger un tableur du syndic ou du règlement de copropriété, et le rapprocher des lots."),
            "copropriete": Langue.texte("L'identité et les références de la copropriété : nom, adresse, logo, syndic."),
            "perimetres": Langue.texte("L'arborescence des bâtiments et des espaces que l'on peut viser."),
            "equipements": Langue.texte("Ce sur quoi l’on intervient — ascenseur, chauffage, plomberie… : leur nom, leur icône, et les périmètres où ils se trouvent."),
            "lots": Langue.texte("Les lots selon le règlement — ce qui les dessert, leurs périmètres, et ce qui ne tombe pas juste."),
            "badges": Langue.texte("Ce que le syndic facture pour un badge ou une télécommande, où ils se programment, et quand commander."),
            "fonctionnement": Langue.texte("Les délais d’archivage et de relance, le gestionnaire du site et les alertes qu’il reçoit."),
            "legal": Langue.texte("Les mentions légales et la politique de confidentialité."),
            "services": Langue.texte("Les services de la copropriété sur un seul écran : ce qui est activé, ce qu'on perd en le coupant, et le lien vers ses réglages."),
            "smtp": Langue.texte("L'envoi des courriels et la relève des réponses par courriel."),
            "whatsapp": Langue.texte("Le canal de diffusion de la résidence : connexion du groupe et pied des messages."),
            "ia": Langue.texte("Le fournisseur, la clé et le réglage de chaque usage de l'assistant."),
            "pages": Langue.texte("L'icône, le libellé de menu, le titre, la description et les onglets de chaque page, et leur ordre dans le menu."),
            "connexion": Langue.texte("Le sous-titre de la page de connexion, et ce que dit le pied de chaque page."),
            "emails": Langue.texte("Le texte et la mise en page de chaque courriel envoyé par le site, avec l'historique des envois."),
            "installation": Langue.texte("Cette installation : son rôle, sa version, son inscription au registre et son bail."),
            "maintenance": Langue.texte("Le suivi technique de l'installation et la garde de ses données — chacun y voit ce que son rôle lui ouvre."),
            "installations": Langue.texte("Les installations CoproFirst inscrites au registre de la référence : leur état, leur contrat, leurs services."),
        ]
    }
    /// L'adresse de chaque onglet sur le site, sous celle de la résidence.
    static let routes: [String: String] = [
        "a_traiter": "/admin",
        "utilisateurs": "/admin?onglet=utilisateurs",
        "audit_lots": "/admin?onglet=audit_lots",
        "telemetry": "/admin?onglet=telemetry",
        "imports": "/admin?onglet=imports",
        "copropriete": "/admin?onglet=copropriete",
        "perimetres": "/admin?onglet=perimetres",
        "equipements": "/admin?onglet=equipements",
        "lots": "/admin?onglet=lots",
        "badges": "/admin?onglet=badges",
        "fonctionnement": "/admin?onglet=fonctionnement",
        "legal": "/admin?onglet=legal",
        "services": "/admin?onglet=services",
        "smtp": "/admin?onglet=smtp",
        "whatsapp": "/admin?onglet=whatsapp",
        "ia": "/admin?onglet=ia",
        "pages": "/admin?onglet=pages",
        "connexion": "/admin?onglet=connexion",
        "emails": "/admin?onglet=emails",
        "installation": "/admin?onglet=installation",
        "maintenance": "/admin?onglet=maintenance",
        "installations": "/admin?onglet=installations",
    ]
    /// Le nom de chaque tâche planifiée (`LIBELLE_TACHE`), par son code servi.
    static var libellesTache: [String: String] {
        [
            "maintenance": Langue.texte("Maintenance hebdomadaire"),
            "backup": Langue.texte("Sauvegarde quotidienne"),
            "bascule": Langue.texte("Bascule actif/standby"),
            "telemetrie": Langue.texte("Agrégation télémétrie"),
            "health_watch": Langue.texte("Surveillance du site"),
            "reliability": Langue.texte("Contrôles de fiabilité"),
            "auto_deploy": Langue.texte("Déploiement automatique"),
            "export_hors_site": Langue.texte("Copie hors site (manuelle)"),
            "mise_a_jour": Langue.texte("Mise à jour de la version"),
            "remise_a_zero_demo": Langue.texte("Remise à zéro de la démo"),
            "conservation_affaires": Langue.texte("Conservation des dossiers"),
            "correctifs_systeme": Langue.texte("Correctifs du système"),
            "audit_securite": Langue.texte("Audit de sécurité nocturne"),
            "canari_ia": Langue.texte("Canari de l'assistant IA"),
            "purges_quotidiennes": Langue.texte("Purges quotidiennes"),
        ]
    }
    /// Le libellé de chaque statut de santé d'une tâche.
    static var libellesStatut: [String: String] {
        [
            "ok": Langue.texte("À jour"),
            "en_cours": Langue.texte("En cours"),
            "pas_actif": Langue.texte("Pas actif à l’heure"),
            "rapport_perdu": Langue.texte("Rapport non reçu"),
            "vigilance": Langue.texte("Points de vigilance"),
            "manquante": Langue.texte("Exécution manquante"),
            "erreur": Langue.texte("En échec"),
            "aucune_execution": Langue.texte("Aucun rapport reçu"),
        ]
    }
    /// Ce que chaque statut veut dire, en une phrase du site.
    static var aidesStatut: [String: String] {
        [
            "ok": Langue.texte("Un rapport est arrivé dans le délai attendu."),
            "en_cours": Langue.texte("La tâche a signalé son démarrage et n’a pas encore rendu son compte rendu."),
            "pas_actif": Langue.texte("Ce nœud n’a pas exécuté la tâche depuis plus de deux nuits, mais l’autre nœud l’a fait : la tâche ne tourne que sur le nœud actif, et après un failover un nœud peut ne pas être actif deux nuits de suite. Au-delà de trois nuits, ou si la tâche elle-même est en retard, la ligne passe au rouge."),
            "rapport_perdu": Langue.texte("La tâche a DÉMARRÉ — elle a écrit son battement de début — mais son compte rendu n'est jamais arrivé. Le ménage a donc bien eu lieu ; c'est la chaîne de remontée qui est rompue. Chercher du côté du réseau, de la clé de maintenance ou du format de la charge utile, pas du côté de la tâche."),
            "vigilance": Langue.texte("Le dernier rapport relève des points à surveiller, sans échec. Leur liste est dans « Contrôles de fiabilité », plus bas."),
            "manquante": Langue.texte("Aucun rapport depuis plus longtemps que la périodicité de la tâche."),
            "erreur": Langue.texte("Le dernier rapport signale un échec."),
            "aucune_execution": Langue.texte("Aucun rapport en base pour cette tâche. Cela ne prouve pas qu'elle n'a pas tourné : un rapport peut avoir échoué à remonter, ou avoir été purgé. Vérifier le journal du nœud avant de conclure."),
        ]
    }
    /// La teinte de chaque statut : la classe `badge-*` du site (`PastilleTeinte`).
    static let teintesStatut: [String: String] = [
        "ok": "badge-green",
        "en_cours": "badge-green",
        "pas_actif": "badge-gray",
        "rapport_perdu": "badge-orange",
        "vigilance": "badge-orange",
        "manquante": "badge-red",
        "erreur": "badge-red",
        "aucune_execution": "badge-red",
    ]
    /// La teinte d'un rôle (`BADGE_ROLE`) ; gris pour une clé inconnue.
    static let teintesRole: [String: String] = [
        "résident": "badge-gray",  // langue : code servi, pas un texte
        "propriétaire": "badge-teal",  // langue : code servi, pas un texte
        "conseil_syndical": "badge-blue",
        "admin": "badge-orange",
        "externe": "badge-yellow",
        "operateur": "badge-purple",
    ]
    /// La teinte d'un statut de compte (`BADGE_STATUT`) ; gris pour une clé inconnue.
    static let teintesStatutCompte: [String: String] = [
        "copropriétaire_résident": "badge-green",  // langue : code servi, pas un texte
        "copropriétaire_bailleur": "badge-blue",  // langue : code servi, pas un texte
        "locataire": "badge-purple",
        "syndic": "badge-orange",
        "mandataire": "badge-gray",
        "aidant": "badge-yellow",
        "admin_technique": "badge-orange",
    ]
    /// Un statut de compte abrégé, pour une liste dense (`LIBELLES_STATUT_ABREGE`).
    static var abregesStatutCompte: [String: String] {
        [
            "copropriétaire_résident": Langue.texte("Copro. résident"),  // langue : code servi, pas un texte
            "copropriétaire_bailleur": Langue.texte("Copro. bailleur"),  // langue : code servi, pas un texte
            "locataire": Langue.texte("Locataire"),
            "syndic": Langue.texte("Syndic"),
            "mandataire": Langue.texte("Mandataire"),
            "aidant": Langue.texte("Aidant (proche)"),
            "admin_technique": Langue.texte("Compte technique"),
        ]
    }
    /// Les statuts de compte dans l'ordre du site : le filtre « Type » des utilisateurs.
    static let ordreStatutsCompte: [String] = ["copropriétaire_résident", "copropriétaire_bailleur", "locataire", "syndic", "mandataire", "aidant", "admin_technique"]
}
// swiftlint:enable line_length
