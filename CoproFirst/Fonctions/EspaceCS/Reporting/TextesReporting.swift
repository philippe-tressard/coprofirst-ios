// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes du Reporting, écrits une fois : ceux de `VueSuiviAffaires.svelte` et
/// `BarresCroisees` (coprofirst v3.61.0) ; la vue et les tests les lisent ici.
enum TextesReporting {
    static var parCategorie: String { Langue.texte("Par catégorie") }
    static var parBatiment: String { Langue.texte("Par bâtiment") }
    static var resumeAssistant: String { Langue.texte("Résumé de l’assistant") }
    static var aucuneAffaire: String { Langue.texte("Aucune affaire ouverte.") }
    static var aucunEntretien: String { Langue.texte("Aucun entretien périodique ouvert.") }
    /// Ce que l'app laisse au site, dit une fois sous le suivi.
    static var surLeSite: String {
        Langue.texte("""
            La relance du syndic, les points CS / Syndic et leurs comptes rendus, les résumés de l’assistant, \
            la fusion des affaires liées, l’export PDF et la synthèse des prestataires se font sur le site.
            """)
    }

    /// « 5 affaires non fermées », « 1 entretien non clos ».
    static func nonFermees(_ nombre: Int, entretien: Bool) -> String {
        switch (entretien, nombre > 1) {
        case (true, true): Langue.texte("entretiens non clos")
        case (true, false): Langue.texte("entretien non clos")
        case (false, true): Langue.texte("affaires non fermées")
        case (false, false): Langue.texte("affaire non fermée")
        }
    }

    /// « de plus de 90 jours » — le délai que le serveur sert.
    static func anciennes(_ delai: Int) -> String {
        Langue.texte("de plus de \(FormatsDuSite.nombre(delai)) jours")
    }

    static func fusionnees(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("affaires fusionnées") : Langue.texte("affaire fusionnée")
    }

    /// « 143 j », et « 143 jours » à VoiceOver.
    static func age(_ jours: Int) -> String { Langue.texte("\(FormatsDuSite.nombre(jours)) j") }
    static func ageLu(_ jours: Int) -> String { Langue.texte("\(FormatsDuSite.nombre(jours)) jours") }
}
