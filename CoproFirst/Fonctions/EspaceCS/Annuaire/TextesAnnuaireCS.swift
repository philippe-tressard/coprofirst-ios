// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Annuaire CS & Syndic », repris du site (`AnnuaireConseil.svelte`,
/// `AnnuaireSyndic.svelte`, `EnteteSyndic.svelte`, `CarteMembre.svelte`, `AideSource`).
/// Ceux qu'il partage avec l'Annuaire des résidents vivent dans `TextesAnnuaire`.
enum TextesAnnuaireCS {
    static var erreurChargement: String { Langue.texte("Erreur chargement annuaire") }
    /// L'en-tête du conseil pendant le chargement : masqué (redacted), jamais lu.
    static let squelette =
        "AG 2026\(Separateur.point)12/06/2026\(Separateur.point)Groupe WhatsApp"  // langue : squelette, jamais lu
    static var nouveauMembreCS: String { Langue.texte("Nouveau membre CS") }
    static var nouveauMembreSyndic: String { Langue.texte("Nouveau membre Syndic") }
    static var ficheMembre: String { Langue.texte("Fiche") }
    /// Le nom est celui que le serveur donne à cet inscrit (#924).
    static func inscritLie(_ nom: String?) -> String {
        nom.map { Langue.texte("Inscrit lié : \($0)") } ?? Langue.texte("Inscrit lié")
    }
    static var delier: String { Langue.texte("Délier") }
    static var aucunInscritLie: String { Langue.texte("Aucun inscrit lié") }
    static var lieeAUnAutre: String { Langue.texte("Fiche liée à un autre inscrit") }
    static func lienARevoir(_ fiche: String, _ inscrit: String) -> String {
        [
            Langue.texte(
                """
                \(fiche) : cette fiche reste liée à un autre inscrit, \(inscrit). \
                Les résidents y verront la photo de ce compte.
                """
            ),
            Langue.texte("Si ce n’est plus la même personne, revenez à la fiche et cliquez sur « Délier »."),
        ].joined(separator: "\n\n")
    }
    static var garderLeLien: String { Langue.texte("Garder le lien") }
    static var revenirALaFiche: String { Langue.texte("Revenir à la fiche") }
    static func resteLiee(_ inscrit: String?) -> String {
        let inscrit = inscrit ?? FormatsDuSite.tiret
        return Langue.texte(
            """
            La fiche est enregistrée, et reste liée à \(inscrit). \
            Pour retirer ce lien, cliquez sur « Délier », puis enregistrez.
            """
        )
    }
    static func ordrePerdu(_ motif: String) -> String {
        Langue.texte("Le nouvel ordre n’est pas enregistré. \(motif)")
    }
    static var aucunInscritTrouve: String {
        Langue.texte("Aucun inscrit lié : il en faut un seul à ce prénom et ce NOM")
    }
    static var monter: String { Langue.texte("Monter") }
    static var descendre: String { Langue.texte("Descendre") }
    static var aucun: String { Langue.texte("Aucun") }
    static var conseilEnregistre: String { Langue.texte("Conseil Syndical enregistré") }
    static var syndicEnregistre: String { Langue.texte("Syndic enregistré") }
    static var retirerTitre: String { Langue.texte("Retirer cette fiche de l'annuaire ?") }
    static var retirerMessage: String {
        Langue.texte("Elle disparaît de l'annuaire des résidents dès l'enregistrement.")
    }

    /// `nom` : le nom affiché que le serveur sert avec la fiche enregistrée.
    static func enregistre(_ nom: String) -> String { Langue.texte("\(nom) enregistré") }

    static func gestes(_ nom: String) -> String { Langue.texte("Gestes pour \(nom)") }

    static func batiment(_ nom: String) -> String { Langue.texte("Bât. \(nom)") }

    /// « AG 2026 · 12/06/2026 », ou ce qui manque.
    static func ag(_ annee: Int?, le date: String?) -> String {
        let debut = annee.map { Langue.texte("AG \(String($0))") } ?? Langue.texte("Année AG non renseignée")
        return FormatsDuSite.lire(date).map { "\(debut)\(Separateur.point)\(FormatsDuSite.dateCourte($0))" } ?? debut
    }

    // En-tête du conseil
    static var voteEnAG: String { Langue.texte("Voté en AG") }
    static var anneeIndication: String { Langue.texte("ex. 2024") }
    static var dateAG: String { Langue.texte("Date de l'AG") }
    static var whatsapp: String { Langue.texte("URL communauté WhatsApp") }
    static let whatsappIndication = "https://chat.whatsapp.com/..."

    // En-tête du syndic
    static var nomSyndic: String { Langue.texte("Nom du syndic") }
    static var nomSyndicIndication: String { Langue.texte("ex. Cabinet Bertrand") }
    static var nomSyndicAbsent: String { Langue.texte("Nom du syndic non renseigné") }
    static var nomDuContrat: String {
        Langue.texte("Vient du contrat de syndic — se change dans Prestataires\(Separateur.fleche)Contrats.")
    }
    static var nomSaisi: String { Langue.texte("Aucun contrat désigné : cette saisie s'affiche.") }
    /// Une source du nom que l'app ne connaît pas (#450) : rien d'affirmé, rien de saisi ici.
    static var nomSourceInconnue: String {
        Langue.texte("Origine du nom à voir sur le site : il ne se change pas ici.")
    }
    static var adresse: String { Langue.texte("Adresse") }
    static var adresseIndication: String { Langue.texte("ex. 12 rue des Lilas, 75015 Paris") }
    static var siteWeb: String { Langue.texte("Espace client (site web)") }

    // Fiche
    static var civilite: String { Langue.texte("Civilité") }
    static var prenom: String { Langue.texte("Prénom") }
    static var nom: String { Langue.texte("Nom") }
    static var fonction: String { Langue.texte("Fonction") }
    static var fonctionIndication: String { Langue.texte("Fonction — ex. Directeur de gérance") }
    static var email: String { Langue.texte("Email") }
    static var telephoneIndication: String { Langue.texte("ex. 01 99 00 12 34") }
    static var ajouterTelephone: String { Langue.texte("N° de téléphone") }

    static func telephones(_ n: Int) -> String { n > 1 ? Langue.texte("Téléphones") : Langue.texte("Téléphone") }
}
