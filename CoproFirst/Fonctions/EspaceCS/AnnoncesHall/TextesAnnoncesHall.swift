// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes des Annonces Hall, écrits une fois : ceux de `OngletAnnoncesHall`,
/// `HistoriqueAnnoncesHall` et `FormulaireAnnonceHall` (coprofirst v3.61.0).
enum TextesAnnoncesHall {
    static var nouvelle: String { Langue.texte("Nouvelle annonce") }
    static var archives: String { Langue.texte("Archives") }
    static var aucune: String { Langue.texte("Aucune annonce de hall") }
    static var aucuneDetail: String { Langue.texte("Créez la première annonce depuis l'onglet « Nouvelle annonce ».") }
    static var archivee: String { Langue.texte("Archivée") }
    static var actualite: String { Langue.texte("Actualité") }
    static var nonEnvoyee: String { Langue.texte("Non envoyée") }
    static var renvoyer: String { Langue.texte("Renvoyer au CS du périmètre") }
    static var archiver: String { Langue.texte("Archiver") }
    static var restaurer: String { Langue.texte("Restaurer") }
    static var supprimer: String { Langue.texte("Supprimer définitivement") }
    static var gestes: String { Langue.texte("Gestes sur l'annonce") }
    /// « Titre » d'une affiche : un titre de RUBRIQUE, « Heading » comme au site (glossaire
    /// `titre_de_rubrique`, décision de coprofirst#3362), quand le titre d'une affaire, d'une idée,
    /// d'une annonce ou d'un sondage reste « Title » (clé « Titre »). Une clé française n'a qu'une
    /// traduction : celle-ci a la sienne, et son français reste « Titre » (`defaultValue`, #559).
    static let titreDeRubrique = LocalizedStringResource(
        "Titre (rubrique)", defaultValue: "Titre")  // langue : le français de la clé, traduit par elle
    static var titre: String { Langue.texte(titreDeRubrique) }
    static var titreExemple: String { Langue.texte("Ex : Coupure d'eau jeudi matin") }
    static var message: String { Langue.texte("Message") }
    static var messageExemple: String { Langue.texte("Le texte de l'affiche…") }
    static var perimetre: String { Langue.texte("Périmètre") }
    static var perimetreAide: String { Langue.texte("Imprimé sur l'affiche : il dit où elle doit être posée.") }
    static var format: String { Langue.texte("Format") }
    static var formatAide: String { Langue.texte("Auto : le serveur choisit le plus grand format où le texte tient.") }
    static var diffusion: String { Langue.texte("Diffusion") }
    static var envoyerCS: String { Langue.texte("Envoyer aux membres du CS du périmètre") }
    static var envoyerSyndic: String { Langue.texte("Envoyer au syndic") }
    static var envoyerAuteur: String { Langue.texte("M'envoyer une copie") }
    static var creer: String { Langue.texte("Créer l'annonce") }
    static var surLeSite: String {
        Langue.texte("""
            Les photos, l’assistant de rédaction, l’aperçu avant envoi, la reprise d’un élément du fil, le partage \
            WhatsApp et le PDF de l’affiche se trouvent sur le site.
            """)
    }

    static func destinataires(_ nombre: Int) -> String {
        nombre > 1
            ? Langue.texte("\(String(nombre)) destinataires") : Langue.texte("\(String(nombre)) destinataire")
    }

    /// « Envoyée le 02/04/2026 14:30 à Lucie Exemple, Marc Démo ».
    static func envoi(_ annonce: AnnonceHall) -> String {
        let quand = FormatsDuSite.dateHeureCourte(annonce.envoyeLe ?? annonce.creeLe)
        return Langue.texte("Envoyée le \(quand) à \(annonce.destinataires.joined(separator: ", "))")
    }

    /// Le compte rendu d'une création, comme le site le dit.
    static func creee(_ annonce: AnnonceHall) -> String {
        let format = annonce.formatLabel
        let nombre = annonce.destinataires.count
        let membres = String(nombre)
        if nombre > 1 { return Langue.texte("Annonce \(format) créée et envoyée à \(membres) membres du CS") }
        if nombre == 1 { return Langue.texte("Annonce \(format) créée et envoyée à \(membres) membre du CS") }
        return Langue.texte("Annonce \(format) créée — aucun membre du CS à notifier sur ce périmètre")
    }

    /// La phrase brève qui suit un geste réussi — celle du site.
    static func fait(_ geste: GesteAnnonceHall, _ annonce: AnnonceHall) -> String {
        switch geste {
        case .renvoyer: Langue.texte("Annonce renvoyée au CS du périmètre")
        case .archiver where annonce.archivee: Langue.texte("Annonce restaurée")
        case .archiver: Langue.texte("Annonce archivée")
        case .supprimer: Langue.texte("Annonce de hall supprimée")
        }
    }

    static func supprimerQuestion(_ annonce: AnnonceHall) -> String {
        Langue.texte("Supprimer « \(annonce.titre) » ?")
    }

    static func supprimerMessage(_ annonce: AnnonceHall) -> String {
        annonce.destinataires.isEmpty
            ? Langue.texte("Son PDF sera effacé ; les photos qu'elle reprend restent.")
            : Langue.texte("""
                Son PDF sera effacé ; les photos qu'elle reprend restent. Elle a déjà été envoyée par courriel : \
                les destinataires la gardent.
                """)
    }
}
