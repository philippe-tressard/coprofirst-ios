// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Comptes & accès », repris du site (`espace-cs/+page.svelte`,
/// `ValidationCompte.svelte`, `#lib/comptes.ts`, `#lib/commandes-acces.ts`).
enum TextesComptesCS {
    static var comptesAValider: String { Langue.texte("Compte(s) à valider") }
    static var demandesDAcces: String { Langue.texte("Demande(s) d'accès") }
    static var titreComptes: String { Langue.texte("Comptes en attente de validation") }
    static var aucunCompte: String { Langue.texte("Aucun compte en attente.") }
    static var titreCommandes: String { Langue.texte("Demandes d'accès (badges / télécommandes)") }
    /// Une file vide, des comptes ou des profils (« À traiter ») : la phrase écrite une fois (#604).
    static var aucuneDemande: String { Langue.texte("Aucune demande en attente.") }
    static var erreurChargement: String { Langue.texte("Erreur de chargement") }

    static func aide(_ nom: String) -> String { Langue.texte("Aidé : \(nom)") }

    // Valider un compte
    static var nouvelArrivant: String { Langue.texte("Nouvel Arrivant") }
    static var nouvelArrivantAide: String {
        Langue.texte("""
            À cocher uniquement pour un nouveau résident qui emménage dans la copropriété. Déclenche \
            automatiquement : message de bienvenue, envoi des consignes de copropriété, demande d'étiquette de \
            boîte aux lettres auprès du syndic, et demande d'ajout sur l'interphone auprès du Conseil Syndical.
            """)
    }
    static var nouvelArrivantMiseEnGarde: String {
        Langue.texte("Ne pas cocher pour un résident existant qui crée simplement son compte.")
    }
    static var batimentLogement: String { Langue.texte("Bâtiment / logement") }
    static var batimentIndication: String { Langue.texte("Ex: Bât. A, Apt. 12…") }
    static var ancienResident: String { Langue.texte("Ancien résident") }
    static var ancienResidentIndication: String { Langue.texte("Nom de l'ancien occupant…") }
    static var accueilEnvoye: String {
        Langue.texte("Actions d'accueil envoyées (bienvenue, consignes, demandes syndic/CS).")
    }

    // Rejeter
    static func rejeterCompte(_ nom: String) -> String { Langue.texte("Rejeter le compte de \(nom) ?") }
    static var compteRejete: String { Langue.texte("Compte rejeté") }

    // Commandes
    static var accepterCommande: String { Langue.texte("Accepter la commande") }
    static var accepterMessage: String {
        Langue.texte("""
            Les codes des badges remis seront posés sur le lot commandé. \
            Laissez vide si vous ne les connaissez pas encore.
            """)
    }
    static var codesLibelle: String { Langue.texte("Codes, séparés par des virgules") }
    static let codesIndication = "4521, 417D5927"
    static var accepter: String { Langue.texte("Accepter") }
    static func rejeterDemande(_ nom: String) -> String { Langue.texte("Rejeter la demande de \(nom) ?") }
    static var commandeApprouvee: String { Langue.texte("Commande approuvée") }
    static var commandeRejetee: String { Langue.texte("Commande rejetée") }
}
