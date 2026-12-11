// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Maintenance », repris du site (`OngletMaintenance.svelte`,
/// `TachesPlanifiees.svelte`, `CarteExportCopropriete.svelte`). Les noms des tâches et de
/// leurs statuts sont GÉNÉRÉS (`TablesAdmin`).
enum TextesMaintenance {
    static var introOperateur: String {
        Langue.texte("""
            Exécution des tâches planifiées sur les nœuds de l'installation. Le nœud actif assure la maintenance \
            applicative (purges, VACUUM) ; le nœud en veille fait son hygiène locale et transmet son rapport au \
            nœud actif.
            """)
    }
    static var introAdmin: String {
        Langue.texte("""
            La supervision technique de l'installation — tâches planifiées, contrôles de fiabilité, base de \
            données — est réservée à l'opérateur de la plateforme.
            """)
    }
    static var santeTitre: String { Langue.texte("Santé des tâches planifiées") }
    static var santeErreur: String { Langue.texte("Impossible d’afficher la santé des tâches") }
    static var exportTitre: String { Langue.texte("Export de la copropriété") }
    static var exportErreur: String { Langue.texte("Dernier export illisible") }
    static var surLeSite: String {
        Langue.texte("""
            Lancer une tâche, l'historique de chaque exécution, les contrôles de fiabilité, le contrôle de santé, \
            la consommation de l'assistant IA, l'export et sa vérification, et la conservation des affaires se \
            font sur le site.
            """)
    }

    static func tache(_ code: String) -> String {
        ReplisServis.libelle(code, dans: TablesAdmin.libellesTache, repli: ReplisServis.valeur)
    }

    static func dernierRapport(_ date: String) -> String { Langue.texte("Dernier rapport : \(date)") }

    static func enRetard(_ noeud: String) -> String { Langue.texte("\(noeud.uppercased()) en retard") }

    static func anomalies(_ nombre: Int, _ jours: Int) -> String {
        let (nombre, jours) = (FormatsDuSite.nombre(nombre), FormatsDuSite.nombre(jours))
        return Langue.texte("\(nombre) exécution(s) en échec ces \(jours) derniers jours.")
    }

    /// Deux phrases entières, avec ou sans la date de l'export.
    static func dernierExport(_ export: DernierExport) -> String {
        guard let archive = export.archive else { return Langue.texte("Aucun export dans le volume des sauvegardes.") }
        let (taille, lignes, fichiers) = (
            FormatsDuSite.octets(export.octets), FormatsDuSite.nombre(export.lignes),
            FormatsDuSite.nombre(export.fichiers)
        )
        let tiret = Separateur.tiret
        guard let creeLe = export.creeLe else {
            return Langue.texte("Dernier export : \(archive)\(tiret)\(taille), \(lignes) lignes, \(fichiers) fichiers.")
        }
        let date = FormatsDuSite.dateHeure(creeLe)
        return Langue.texte(
            "Dernier export : \(archive)\(tiret)\(taille), \(lignes) lignes, \(fichiers) fichiers, le \(date).")
    }
}
