// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes de « Prestataires », écrits une fois — ceux du site
/// (`OngletPrestataires`, `CartePrestataire`, `NotationsPrestataire`,
/// `OngletContrats`, `CarteContrat`, `OngletConsommations`).
enum TextesPrestataires {
    // Prestataires
    static var recherche: String { Langue.texte("Nom, métier, équipement, contact, téléphone…") }
    static var categorie: String { Langue.texte("Catégorie") }
    static var contrat: String { Langue.texte("Contrat") }
    static var tous: String { Langue.texte("Tous") }
    static var aucunPrestataire: String { Langue.texte("Aucun prestataire") }
    static var aucunPrestatairePourCriteres: String { Langue.texte("Aucun prestataire pour ces critères") }
    static func aucunActif(_ filtre: Bool) -> String {
        filtre ? Langue.texte("Aucun prestataire actif pour ces critères") : Langue.texte("Aucun prestataire actif")
    }
    static var archivesRangees: String {
        Langue.texte("Les fiches archivées sont rangées dans les Archives, ci-dessous.")
    }
    static var archives: String { Langue.texte("📁 Archives") }
    static func sousContrat(_ n: Int) -> String { Langue.texte("📄 Sous contrat (\(String(n)))") }
    static var adresse: String { Langue.texte("Adresse") }
    static var contrats: String { Langue.texte("Contrats") }
    static var prochaineVisite: String { Langue.texte("Prochaine visite") }
    /// L'indication de l'en-tête d'une fiche prestataire ou d'un contrat (`EnTeteDepliable`, #601).
    static var deplierFiche: String { Langue.texte("Déplie la fiche") }
    static var replierFiche: String { Langue.texte("Replie la fiche") }
    static func avisDuConseil(_ n: Int) -> String { Langue.texte("Avis du conseil syndical (\(String(n)))") }

    /// Une liste reçue mais illisible : seul son onglet est touché (#726).
    static var listeIllisible: String {
        Langue.texte("Cette liste n'a pas pu être lue. Les autres onglets restent disponibles.")
    }

    // Contrats
    static func contratsActifs(_ n: Int) -> String {
        n > 1 ? Langue.texte("\(String(n)) contrats actifs") : Langue.texte("\(String(n)) contrat actif")
    }
    static func sansEcheance(_ n: Int) -> String { Langue.texte("\(String(n)) sans échéance") }
    static var aucunContrat: String { Langue.texte("Aucun contrat") }
    static var aucunContratActif: String { Langue.texte("Aucun contrat actif") }
    static var contratsArchivesRanges: String {
        Langue.texte("Les contrats archivés sont rangés dans les Archives, ci-dessous.")
    }
    static var sansIntervenant: String { Langue.texte("sans intervenant") }
    static var sansEcheanceCapsule: String { Langue.texte("Sans échéance") }
    static var leContrat: String { Langue.texte("Le contrat") }
    static var debut: String { Langue.texte("Début") }
    static var dureeInitiale: String { Langue.texte("Durée initiale") }
    static var frequence: String { Langue.texte("Fréquence") }
    static var description: String { Langue.texte("Description") }
    static func documents(_ n: Int) -> String { Langue.texte("Documents (\(String(n)))") }

    // Résiliation et remplacement (`CarteContrat.svelte`, contrat 1.29.0, #185)
    static func remplacePar(_ prestataire: String, des debut: String) -> String {
        Langue.texte("🔁 Remplacé par \(prestataire)\(Separateur.point)dès le \(FormatsDuSite.dateCourte(debut))")
    }
    static func resilie(_ date: String, passe: Bool) -> String {
        let jour = FormatsDuSite.dateCourte(date)
        return passe ? Langue.texte("Résilié le \(jour)") : Langue.texte("Résilié au \(jour)")
    }
    static func remplace(_ prestataire: String, resilieAu: String?) -> String {
        guard let resilieAu else { return Langue.texte("🔁 Remplace \(prestataire)") }
        return Langue.texte("🔁 Remplace \(prestataire) (résilié au \(FormatsDuSite.dateCourte(resilieAu)))")
    }
    static var libelleResilieLe: String { Langue.texte("Résilié le") }
    static var libelleRemplacePar: String { Langue.texte("Remplacé par") }
    static var libelleRemplace: String { Langue.texte("Remplace") }
    /// La ligne du détail : « Contrat — Prestataire » (`SEPARATEUR.tiret`).
    static func lie(_ contrat: ContratLie) -> String {
        "\(contrat.libelle)\(Separateur.tiret)\(contrat.prestataireNom)"
    }
    static var aucunDocument: String { Langue.texte("Aucun document.") }

    // Consommations
    static var compteur: String { Langue.texte("Compteur") }
    static var aucunReleve: String { Langue.texte("Aucun relevé") }
    static func index(_ valeur: String) -> String { Langue.texte("Index \(valeur)") }
    static var releveSansIndex: String { Langue.texte("Relevé sans index") }
    static var photoDuReleve: String { Langue.texte("Relevé de compteur") }
    static var aucunFournisseur: String { Langue.texte("Aucun fournisseur") }

    /// Les gestes du conseil syndical, que l'app ne porte pas encore (coprofirst#2507) ;
    /// noter, corriger et retirer un avis, si (#207).
    static var gestesSurLeSite: String {
        Langue.texte("""
            Ajouter ou corriger une fiche, un contrat ou un relevé, archiver : ces gestes du conseil syndical se \
            font sur le site de la résidence.
            """)
    }
}
