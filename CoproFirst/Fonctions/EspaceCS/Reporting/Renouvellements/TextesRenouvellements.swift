// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les textes de Reporting › Renouvellements, écrits une fois : ceux de
/// `VueRenouvellements*.svelte` (coprofirst v3.73.0) ; la vue et les tests les lisent ici.
enum TextesRenouvellements {
    static var titre: String { Langue.texte("Renouvellements") }
    static var contratsEnPreavis: String { Langue.texte("Contrats en préavis") }
    static var auditsAPlanifier: String { Langue.texte("Audits à (re)planifier") }
    static var preavisEnCours: String { Langue.texte("Préavis en cours") }
    static var actif: String { Langue.texte("Actif") }
    static var reconduit: String { Langue.texte("♻ Reconduit") }
    static var datesManquantes: String { Langue.texte("Dates manquantes") }
    static var echeancesFutures: String { Langue.texte("Échéances futures") }
    /// Ce que les groupes du site ne rangent pas (#511) : rien n'y est affirmé de la date.
    static var autresEcheances: String { Langue.texte("Autres échéances") }
    static var diagnosticsIntro: String {
        Langue.texte("""
            Échéances issues de Résidence / Diagnostics et Contrôles Réglementaires, calculées depuis le \
            dernier rapport + fréquence légale.
            """)
    }
    static var aucunDiagnostic: String { Langue.texte("Aucun diagnostic applicable") }
    static var aucunDiagnosticDetail: String { Langue.texte("Tous les diagnostics sont non applicables.") }
    static var depasse: String { Langue.texte("Dépassé") }
    static var permanent: String { Langue.texte("Permanent") }
    static var permanentIntro: String {
        Langue.texte("Diagnostics à validité permanente (sauf si révision nécessaire).")
    }
    static var permanentBadge: String { Langue.texte("✓ Permanent") }

    static func echeancesAnnee(_ annee: Int) -> String { Langue.texte("Échéances contrats en \(String(annee))") }
    static func contratsTitre(_ annee: Int) -> String {
        Langue.texte("Contrats prestataires — échéances \(String(annee))")
    }

    static func contratsIntro(_ annee: Int, preavis: Int) -> String {
        let an = String(annee)
        let mois = String(preavis)
        // Une clé par nombre, pour le pluriel anglais (« 1 month », « 3 months ») ; le français est le même.
        return preavis == 1
            ? Langue.texte("Contrats dont la fin ou le préavis tombe en \(an). Préavis de 1 mois.")
            : Langue.texte("Contrats dont la fin ou le préavis tombe en \(an). Préavis de \(mois) mois.")
    }

    static func aucuneEcheance(_ annee: Int) -> String {
        Langue.texte("Aucune échéance de contrat en \(String(annee))")
    }
    static func diagnosticsTitre(_ annee: Int) -> String {
        Langue.texte("Diagnostics et Contrôles Réglementaires")
            + "\(Separateur.tiret)\(String(annee))–\(String(annee + 10))"
    }

    static func aFaireEn(_ annee: Int) -> String { Langue.texte("À faire en \(String(annee))") }
    static func audits(_ nombre: Int) -> String {
        nombre > 1 ? Langue.texte("\(String(nombre)) audits") : Langue.texte("\(String(nombre)) audit")
    }
    static func groupe(_ titre: String, _ nombre: Int) -> String { "\(titre) (\(nombre))" }

    /// « 01/12/2023 → 30/11/2026 · préavis dès 31/08/2026 ».
    static func periode(_ contrat: ContratARenouveler) -> String {
        let dates = "\(FormatsDuSite.date(contrat.dateDebut))\(Separateur.fleche)\(FormatsDuSite.date(contrat.dateFin))"
        guard contrat.datePreavis != nil else { return dates }
        return dates + Separateur.point + Langue.texte("préavis dès \(FormatsDuSite.date(contrat.datePreavis))")
    }

    /// « Ascenseurs Exemple · N° ASC-2023-07 · ★ 2,5 (4 avis) ».
    static func prestataire(_ contrat: ContratARenouveler) -> String {
        [contrat.prestataireNom, contrat.numeroContrat.map { Langue.texte("N° \($0)") }, note(contrat)]
            .compactMap(\.self).joined(separator: Separateur.point)
    }

    /// « ★ 2,5 (4 avis) », ou rien sans note.
    static func note(_ contrat: ContratARenouveler) -> String? {
        guard let note = contrat.noteMoyenne else { return nil }
        let moyenne = FormatsDuSite.nombre(note)
        // Une clé pour un avis, une pour plusieurs : « 1 review », « 4 reviews » (comme l'Android).
        return contrat.nbNotations == 1
            ? Langue.texte("★ \(moyenne) (1 avis)")
            : Langue.texte("★ \(moyenne) (\(String(contrat.nbNotations)) avis)")
    }

    static func dernierRapport(_ jour: String?) -> String {
        Langue.texte("Dernier rapport : \(FormatsDuSite.date(jour))")
    }
    static func prochaineEcheance(_ jour: String?) -> String {
        Langue.texte("Prochaine échéance : \(FormatsDuSite.date(jour))")
    }
}
