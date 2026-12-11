// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes des « Délégations aidant », écrits une fois : ceux de la page du site
/// (`routes/(app)/delegations/+page.svelte`, v3.61.0) ; la vue et les tests les lisent ici.
enum TextesDelegations {
    static var personneAidee: String { Langue.texte("Personne aidée") }
    static var aidant: String { Langue.texte("Aidant") }
    static var aucune: String { Langue.texte("Aucune délégation.") }
    static var nouvelle: String { Langue.texte("Nouvelle délégation") }
    static var titreFormulaire: String { Langue.texte("Nouvelle délégation aidant") }
    static var accepter: String { Langue.texte("Accepter") }
    static var revoquer: String { Langue.texte("Révoquer") }
    static var revoquerQuestion: String { Langue.texte("Révoquer cette délégation ?") }
    static var annuler: String { Langue.texte("Annuler") }
    static var enregistrer: String { Langue.texte("Enregistrer") }
    static var mandant: String { Langue.texte("Personne aidée (mandant)") }
    static var procheAidant: String { Langue.texte("Proche aidant") }
    static var choisir: String { Langue.texte("Choisir…") }
    static var motif: String { Langue.texte("Motif") }
    static var motifExemple: String { Langue.texte("Ex : Assistance personne âgée") }
    static var dateFin: String { Langue.texte("Date de fin") }
    static var avecDateFin: String { Langue.texte("Fixer une date de fin") }
    static var sansDate: String { Langue.texte("Sans date, la délégation reste valable sans limite.") }
    static var avertissement: String {
        Langue.texte("""
            L'aidant devra accepter la délégation. Il pourra consulter à la place de la personne aidée ce qui lui est \
            adressé, sans agir en son nom. L'accès aidant ne constitue pas une procuration d'AG.
            """)
    }
    static var residentsIndisponibles: String {
        Langue.texte("""
            Les menus « mandant » et « aidant » sont vides : la liste des résidents n'a pas pu être chargée — ce \
            n'est pas qu'aucun résident n'est éligible.
            """)
    }
    static var acceptee: String { Langue.texte("Délégation acceptée") }
    static var revoquee: String { Langue.texte("Délégation révoquée") }
    static var creee: String { Langue.texte("Délégation créée") }

    /// « Du 02/04/2026 au 30/06/2026 », ou « Du 02/04/2026 — illimité ».
    static func periode(_ delegation: Delegation) -> String {
        let debut = FormatsDuSite.dateCourte(delegation.dateDebut)
        guard let fin = delegation.dateFin else { return Langue.texte("Du \(debut)\(Separateur.tiret)illimité") }
        return Langue.texte("Du \(debut) au \(FormatsDuSite.dateCourte(fin))")
    }
}
