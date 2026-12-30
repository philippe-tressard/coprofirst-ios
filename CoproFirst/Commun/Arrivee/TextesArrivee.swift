// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes d'une arrivée ou d'un achat déclaré : ceux du site (`i18n/en/arrivee.ts`), tels quels — la
/// politique de confidentialité de la résidence les décrit. Ceux de l'app sont à la fin.
enum TextesArrivee {
    // Les questions.
    static var titre: String { Langue.texte("Votre arrivée ou votre achat") }
    static func emmenage(parLeConseil: Bool) -> String {
        parLeConseil
            ? Langue.texte("A-t-elle emménagé récemment ?") : Langue.texte("Emménagez-vous dans la résidence ?")
    }
    /// Sous la question, à la personne elle-même : « Oui » n'est pas « créer seulement son compte ».
    static var emmenageAide: String {
        Langue.texte("""
            « Oui » si vous arrivez ou venez d’arriver. « Non » si vous y habitez déjà et créez seulement votre compte.
            """)
    }
    static func achat(parLeConseil: Bool) -> String {
        parLeConseil ? Langue.texte("A-t-elle acheté récemment ?") : Langue.texte("Avez-vous acheté récemment ?")
    }
    static var dateAchat: String { Langue.texte("Date de l’achat") }
    static var debutBail: String { Langue.texte("Début du bail") }
    static var biens: String { Langue.texte("Biens concernés") }
    static func nature(_ nature: NatureDuBien) -> String {
        switch nature {
        case .logement: Langue.texte("Logement")
        case .cave: Langue.texte("Cave")
        case .parking: Langue.texte("Parking")
        }
    }
    static var numero: String { Langue.texte("Numéro, si vous le connaissez") }
    static var numeroIndication: String { Langue.texte("Ex. 12, ou 12, 13 s’il y en a deux") }
    static var ancien: String { Langue.texte("Ancien copropriétaire") }
    static var ancienAide: String { Langue.texte("Laissez vide si vous ne savez pas.") }
    static var aPlusieurs: String { Langue.texte("Est-ce un achat à plusieurs ?") }
    static var enSociete: String { Langue.texte("Le bien appartient-il à une société (SCI…) ?") }
    static var nomSociete: String { Langue.texte("Nom de la société") }
    static var interphone: String { Langue.texte("Nom pour l’interphone et la boîte aux lettres") }
    static var interphoneAide: String { Langue.texte("Seulement s’il diffère du nom du compte.") }

    // Les réponses relues.
    static var emmenagementRecent: String { Langue.texte("Emménagement récent") }
    static var achatRecent: String { Langue.texte("Achat récent") }
    static var achatAPlusieurs: String { Langue.texte("Achat à plusieurs") }
    static var societeProprietaire: String { Langue.texte("Société propriétaire") }
    static var nomInterphone: String { Langue.texte("Nom pour l’interphone") }
    static var nonPrecise: String { Langue.texte("non précisé") }

    // Mon profil.
    static var invitation: String {
        Langue.texte("""
            Vous venez d’emménager ou d’acheter ? Dites-le au conseil syndical : il mettra vos lots et vos accès \
            à jour plus facilement. Tout est facultatif.
            """)
    }
    static var repondre: String { Langue.texte("Répondre") }
    static var modifier: String { Langue.texte("Modifier") }
    static var enregistrees: String { Langue.texte("Réponses enregistrées") }
    static var effacer: String { Langue.texte("Effacer mes réponses") }
    static var effacerQuestion: String {
        Langue.texte("Le conseil syndical ne les lira plus. Vous pourrez répondre à nouveau.")
    }
    static var effacees: String { Langue.texte("Réponses effacées") }
    static var traitees: String { Langue.texte("Le conseil syndical a traité vos réponses.") }

    // Le conseil.
    static var titreFiche: String { Langue.texte("Arrivée ou achat") }
    static var completer: String { Langue.texte("Compléter") }
    static var illisibles: String { Langue.texte("Les réponses sur l’arrivée n’ont pas pu être lues.") }
    static var preparerLeBail: String { Langue.texte("Préparer le bail") }
    static func preparerLeBail(_ lot: String) -> String { Langue.texte("Préparer le bail : \(lot)") }
    static var rienAEnregistrer: String { Langue.texte("Compte fermé ou en attente : rien à enregistrer.") }
    static var traite: String { Langue.texte("Traité") }
    static var noteTraite: String { Langue.texte("Noté comme traité") }
    static var lotsDeSociete: String { Langue.texte("Lots au nom de la société déclarée") }
    static var lotsDeSocieteAide: String {
        Langue.texte("""
            Le fichier du syndic met ces lots au nom de cette société. Cochez ceux qui sont à cette personne :
            """)
    }
    static var rattacher: String { Langue.texte("Rattacher ces lots") }
    static var rattaches: String { Langue.texte("Lots de la société rattachés à ce compte.") }
    static func nonRattaches(_ erreur: String) -> String {
        Langue.texte("Les lots de la société ne sont pas rattachés : \(erreur)")
    }

    // Les lots que le nom ne suffit pas à attribuer (#873).
    static var lotsDuNom: String { Langue.texte("Lots à ce nom de famille") }
    static var lotsDuNomAide: String {
        Langue.texte("""
            Le fichier du syndic met ces lots à ce nom de famille, sans nommer cette personne en entier. Cochez \
            ceux qui sont à elle :
            """)
    }
    static var lotsDUnHomonyme: String {
        Langue.texte("""
            Une autre personne porte le même nom et le même prénom. Cochez les lots de celle dont voici le compte :
            """)
    }
    static var portentAussiCeNom: String { Langue.texte("Portent aussi ce nom :") }
    static var lotsDuNomIllisibles: String { Langue.texte("Les lots à ce nom de famille n’ont pas pu être lus.") }
    static var lotsDuNomRattaches: String { Langue.texte("Lots rattachés à ce compte.") }

    // Propres à l'app : elle n'enregistre pas de vente.
    static func venteSurLeSite(_ lot: String) -> String {
        Langue.texte("\(lot) : la vente s’enregistre sur le site de la résidence.")
    }
    static var lotARetrouver: String {
        Langue.texte("Lot à retrouver : la vente s’enregistre sur le site de la résidence.")
    }
}
