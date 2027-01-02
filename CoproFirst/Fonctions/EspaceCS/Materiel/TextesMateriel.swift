// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Matériel & clés », ceux du site (`OngletMateriel.svelte` et ses composants,
/// `lib/materiel.ts`) : écrits une fois, lus par les vues et les tests.
enum TextesMateriel {
    // La liste.
    static var ajouter: String { Langue.texte("Ajouter une clé ou un matériel") }
    static var recherche: String { Langue.texte("C-04, toit, tondeuse…") }
    static var type: String { Langue.texte("Type") }
    static var suivi: String { Langue.texte("Suivi") }
    static var tous: String { Langue.texte("Tous") }
    static var videTitre: String { Langue.texte("Aucune clé, aucun matériel") }
    static var videMessage: String {
        Langue.texte("Un nom et un rangement suffisent pour commencer ; les étiquettes s’impriment après.")
    }
    static var rien: String { Langue.texte("Rien ne correspond") }
    static var rienHorsArchives: String { Langue.texte("Rien ne correspond hors des Archives") }
    static var toutArchive: String { Langue.texte("Tout est archivé") }
    static func vide(_ vide: VideMateriel) -> String {
        switch vide {
        case .aucun: videTitre
        case .toutArchive: toutArchive
        case .rien: rien
        case .rienHorsArchives: rienHorsArchives
        }
    }
    static var erreurTitre: String { Langue.texte("Impossible d’afficher les clés et le matériel") }
    static var archives: String { Langue.texte("Archives") }
    static var deplier: String { Langue.texte("Déplie la fiche") }
    static var replier: String { Langue.texte("Replie la fiche") }

    static func nature(_ nature: NatureObjet) -> String {
        switch nature {
        case .cle: Langue.texte("🔑 Clés")
        case .materiel: Langue.texte("🧰 Matériel")
        case .consommable: Langue.texte("💡 Consommables")
        }
    }

    /// Le titre d'un bandeau : son type au pluriel ; une phrase de repli pour un type inconnu, jamais son code.
    static func bandeau(_ bandeau: BandeauObjets) -> String {
        switch bandeau {
        case .type(let nature): self.nature(nature)
        case .autre: ReplisServis.type
        case .archives: archives
        }
    }

    static func suivi(_ suivi: SuiviObjet) -> String {
        switch suivi {
        case .enMain: Langue.texte("En main")
        case .enRetard: Langue.texte("En retard")
        case .aVerifier: Langue.texte("À vérifier")
        case .aRegler: Langue.texte("En panne ou introuvable")
        case .epuise: Langue.texte("Épuisé")
        }
    }

    // La carte.
    static func titre(_ objet: ObjetCommun) -> String { objet.repere + Separateur.tiret + objet.libelle }

    /// L'état SERVI, en clair et teinté (`ETATS_OBJET`) ; un état qu'une installation plus
    /// récente servirait se dit par la phrase de repli.
    static func etat(_ code: String) -> (libelle: String, badge: String) {
        switch EtatObjet(rawValue: code) {
        case .disponible: (Langue.texte("À sa place"), "badge-green")
        case .sorti: (Langue.texte("En main"), "badge-blue")
        case .enPanne: (Langue.texte("En panne"), "badge-orange")
        case .introuvable: (Langue.texte("Introuvable"), "badge-red")
        case .epuise: (Langue.texte("Épuisé"), "badge-red")
        case nil: (ReplisServis.etat, "badge-gray")
        }
    }

    static func reste(_ disponibles: Int, sur total: Int) -> String {
        Langue.texte("\(disponibles) sur \(total) à sa place")
    }
    static var enRetard: String { Langue.texte("En retard") }
    static var aVerifier: String { Langue.texte("À vérifier") }
    static func range(_ rangement: String) -> String { "📍 " + rangement }
    static func tenuParVous(depuis date: String) -> String { Langue.texte("👤 Vous l’avez depuis le \(date)") }
    static func enMain(_ nom: String, depuis date: String) -> String { Langue.texte("👤 \(nom), depuis le \(date)") }
    static var vous: String { Langue.texte("Vous") }
    static func depuis(_ date: String) -> String { Langue.texte("depuis le \(date)") }
    static func retourAttendu(_ date: String) -> String { Langue.texte("retour attendu le \(date)") }
    static var gardePermanenteCourt: String { Langue.texte("garde permanente") }
    static func notePar(_ auteur: String) -> String { Langue.texte("noté par \(auteur)") }
    static func vu(le date: String, par nom: String?) -> String {
        nom.map { Langue.texte("Vu le \(date) par \($0)") } ?? Langue.texte("Vu le \(date)")
    }
    static func ajoute(le date: String) -> String { Langue.texte("Ajouté le \(date)") }
    static func derniere(_ nom: String, _ date: String) -> String {
        Langue.texte("dernière personne : \(nom), \(date)")
    }
    static func perdus(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("\(nombre) exemplaires perdus") : Langue.texte("\(nombre) exemplaire perdu")
    }

    // Les gestes.
    static var jePrends: String { Langue.texte("Je prends") }
    static var jeRends: String { Langue.texte("Je rends") }
    static var rendu: String { Langue.texte("Rendu") }
    static var jeLePrends: String { Langue.texte("Je le prends") }
    static var confier: String { Langue.texte("Confier à…") }
    static var autreDate: String { Langue.texte("Autre date") }
    static var perdu: String { Langue.texte("Perdu") }
    static var vu: String { Langue.texte("Vu") }
    static var introuvable: String { Langue.texte("Introuvable") }
    static var retrouve: String { Langue.texte("Retrouvé") }
    static var enPanne: String { Langue.texte("En panne") }
    static var repare: String { Langue.texte("Réparé") }
    static var declarerPerdu: String { Langue.texte("Déclarer perdu") }
    static func perduPar(_ nom: String, _ repere: String) -> String {
        Langue.texte("\(nom) a perdu \(repere) ? L’exemplaire ne compte plus parmi ceux qui restent.")
    }
    static func plusASaPlace(_ repere: String) -> String {
        Langue.texte("Un exemplaire de \(repere) n’est plus à sa place ? Il ne compte plus parmi ceux qui restent.")
    }
    /// Lu par VoiceOver sur un geste d'une ligne : de quelle fiche il s'agit.
    /// Le nom d'un geste pour VoiceOver : sur quelle fiche et, pour un exemplaire sorti, chez qui (#950).
    static func geste(_ libelle: String, sur repere: String, chez detenteur: String? = nil) -> String {
        [libelle, repere, detenteur].compactMap { $0 }.joined(separator: Separateur.tiret)
    }

    // Les annonces, composées de ce que le serveur REND.
    static func annonceRetour(_ repere: String, _ date: String) -> String {
        Langue.texte("\(repere) : retour attendu le \(date)")
    }
    static func annoncePermanente(_ repere: String) -> String { Langue.texte("\(repere) : garde permanente") }
    static func annonceRendu(_ repere: String, _ rangement: String) -> String {
        Langue.texte("\(repere) est rendu : \(rangement)")
    }
    static func annonceConfie(_ repere: String) -> String { Langue.texte("\(repere) est confié") }
    static func annonceVu(_ repere: String) -> String { Langue.texte("\(repere) : vu aujourd’hui") }
    static func annoncePerdu(_ repere: String) -> String { Langue.texte("\(repere) : un exemplaire perdu") }
    static func annonceRetrouve(_ repere: String) -> String { Langue.texte("\(repere) est retrouvé") }
    static func annoncePanne(_ repere: String) -> String { Langue.texte("\(repere) est noté en panne") }
    static func annonceRepare(_ repere: String) -> String { Langue.texte("\(repere) fonctionne de nouveau") }
    static var ficheAjoutee: String { Langue.texte("Fiche ajoutée") }
    static var ficheEnregistree: String { Langue.texte("Fiche enregistrée") }
    static var ficheSupprimee: String { Langue.texte("Fiche supprimée") }
    static func auxArchives(_ repere: String) -> String {
        Langue.texte("\(repere) est aux Archives, en bas de la liste.")
    }
    static var ficheAbsente: String { Langue.texte("Cette fiche n’existe plus.") }
    static var restauree: String { Langue.texte("Fiche restaurée") }

    // La fiche ouverte.
    /// « Note » d'une fiche : une remarque (« Note|fiche » du site, coprofirst#4379), quand la clé « Note » est
    /// la note sur 5 d'un avis (« Rating »). Une clé française n'a qu'une traduction : celle-ci a la sienne (#559).
    static let noteDeFiche = LocalizedStringResource(
        "Note (fiche)", defaultValue: "Note")  // langue : le français de la clé, traduit par elle
    static var note: String { Langue.texte(noteDeFiche) }
    static var quiLAEu: String { Langue.texte("Qui l’a eu") }
    static var personneEncore: String { Langue.texte("Personne ne l’a encore rendu") }
    static func periode(du debut: String, au fin: String) -> String { Langue.texte("du \(debut) au \(fin)") }
    static var perduCourt: String { Langue.texte("perdu") }
    static func retourEnregistrePar(_ auteur: String) -> String { Langue.texte("retour enregistré par \(auteur)") }
    static var deplierHistorique: String { Langue.texte("Déplie l’historique") }
    static var replierHistorique: String { Langue.texte("Replie l’historique") }
    static var historiqueIllisible: String { Langue.texte("L’historique n’a pas pu être lu.") }
    static var etiquette: String { Langue.texte("Imprimer son étiquette (PDF)") }
    static func etiquettes(_ nature: NatureObjet?) -> String {
        switch nature {
        case .cle: Langue.texte("Étiquettes des clés (PDF)")
        case .materiel: Langue.texte("Étiquettes du matériel (PDF)")
        case .consommable: Langue.texte("Étiquettes des consommables (PDF)")
        case nil: Langue.texte("Toutes les étiquettes (PDF)")
        }
    }
    static var corriger: String { Langue.texte("Corriger la fiche") }
    static var archiver: String { Langue.texte("Archiver") }
    static var restaurer: String { Langue.texte("Restaurer") }
    static var supprimer: String { Langue.texte("Supprimer la fiche") }
    static var supprimerBouton: String { Langue.texte("Supprimer") }
    static func supprimerQuoi(_ repere: String, _ libelle: String) -> String {
        Langue.texte("\(repere) « \(libelle) », son historique et ses photos")
    }
    static var plusDeGestes: String { Langue.texte("Autres gestes") }
    /// Le « ⋯ » de la fiche, à côté de celui de la place : deux menus d'une carte, deux noms (#950).
    static var gererLaFiche: String { Langue.texte("Gérer la fiche") }
}

/// Les mots des feuilles : « Confier à… », « Autre date », la fiche.
enum TextesSaisieMateriel {
    static func confierTitre(_ repere: String) -> String { Langue.texte("Confier \(repere)") }
    static func passeDe(_ repere: String, _ nom: String) -> String {
        Langue.texte("\(repere) passe de \(nom) à quelqu’un d’autre.")
    }
    static func quitteSaPlace(_ repere: String) -> String {
        Langue.texte("Un exemplaire de \(repere) quitte sa place.")
    }
    static var listesIllisibles: String { Langue.texte("Impossible d’afficher les listes") }
    static var aQui: String { Langue.texte("À qui") }
    static var unCompte: String { Langue.texte("Un compte du site") }
    static var unPrestataire: String { Langue.texte("Un prestataire") }
    static var uneAutrePersonne: String { Langue.texte("Une autre personne") }
    static var personne: String { Langue.texte("Personne") }
    static var prestataire: String { Langue.texte("Prestataire") }
    static var choisir: String { Langue.texte("Choisir") }
    static var prevenue: String {
        Langue.texte("La personne est prévenue dans l’application, sans détail sur ce qui est confié.")
    }
    static var aidePersonne: String {
        Langue.texte("""
            Lu par le conseil syndical et l’administration seulement. Le téléphone et le courriel s’effacent \
            au retour ; le nom, 12 mois après, ou 3 ans pour la dernière personne à l’avoir eu.
            """)
    }
    static var retourLe: String { Langue.texte("Retour attendu le") }
    static var gardePermanente: String { Langue.texte("Garde permanente") }
    static var aidePermanente: String {
        Langue.texte("Aucune date, aucun rappel : il reste en main tant que personne ne le rend.")
    }
    static var aideRappel: String {
        Langue.texte("Passé ce jour, un rappel part : à la personne si elle a un compte, sinon à qui l’a confié.")
    }
    static var confierBouton: String { Langue.texte("Confier") }
    static func genre(_ genre: SaisieRemise.Genre) -> String {
        switch genre {
        case .compte: unCompte
        case .prestataire: unPrestataire
        case .exterieur: uneAutrePersonne
        }
    }

    static var nouvelleFiche: String { Langue.texte("Nouvelle fiche") }
    static var nom: String { Langue.texte("Nom") }
    /// Aucune indication pour un type que l'app ne connaît pas : la feuille ne le présente pas comme une clé.
    static func nomIndication(_ nature: NatureObjet?) -> String {
        switch nature {
        case .cle: Langue.texte("Toit du bâtiment 2, local technique…")
        case .materiel: Langue.texte("Tondeuse, échelle…")
        case .consommable: Langue.texte("Ampoule E27, pile AA…")
        case nil: ""
        }
    }
    static func natureSeule(_ nature: NatureObjet) -> String {
        switch nature {
        case .cle: Langue.texte("Clé")
        case .materiel: Langue.texte("Matériel")
        case .consommable: Langue.texte("Consommable")
        }
    }
    static var rangement: String { Langue.texte("Rangement") }
    static var rangementIndication: String { Langue.texte("Boîte à clés du local vélos, crochet 4") }
    static var rangementsConnus: String { Langue.texte("Rangements déjà saisis") }
    static var lieuExact: String { Langue.texte("Lieu exact") }
    static var perimetre: String { Langue.texte("Périmètre") }
    static var quantite: String { Langue.texte("Quantité") }
    static var quantiteAide: String { Langue.texte("Les exemplaires identiques, sous un seul repère.") }
    static var quantiteAuSite: String { Langue.texte("Cette quantité se règle sur le site.") }
    static var repere: String { Langue.texte("Repère sur l’étiquette") }
    static var repereVide: String { Langue.texte("Vide, le numéro suivant de la série.") }
    static var repereChange: String { Langue.texte("Le changer oblige à réimprimer l’étiquette.") }
    static var resteAuSite: String {
        Langue.texte("Ce qu’une clé ouvre et les photos se règlent sur le site.")
    }
}
