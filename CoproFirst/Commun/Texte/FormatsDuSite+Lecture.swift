// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Les formats d'une date SERVIE en chaîne ISO : lue à la règle du client généré
/// (`TranscodeurDates`, #603), d'où `ClientAPI`. À part de `FormatsDuSite.swift` pour le widget
/// de la montre, qui compile les textes sans le client et ne lit aucune date servie
/// (`excludes` de `CoproFirstWatchWidget`, `project.yml`).
extension FormatsDuSite {
    /// Une date telle que l'API la sert (chaîne ISO), lue comme `new Date()` la lit.
    static func date(_ iso: String?) -> String { date(lire(iso)) }
    static func dateCourte(_ iso: String?) -> String { dateCourte(lire(iso)) }
    static func dateLongue(_ iso: String?) -> String { dateLongue(lire(iso)) }
    static func dateHeure(_ iso: String?) -> String { dateHeure(lire(iso)) }
    static func dateHeureCourte(_ iso: String?) -> String { dateHeureCourte(lire(iso)) }
    static func heure(_ iso: String?) -> String { heure(lire(iso)) }

    static func jourCourt(_ iso: String?, semaine: Bool = true, maintenant: Date = .now) -> String {
        jourCourt(lire(iso), semaine: semaine, maintenant: maintenant)
    }

    static func moisAnnee(_ mois: String?) -> String { moisAnnee(lire(mois.map { "\($0)-15" })) }

    /// `fmtMoisCourt` : « nov. » — le nom court d'un mois, de 1 à 12.
    static func moisCourt(_ mois: Int) -> String {
        lire(String(format: "2000-%02d-15", mois))?.formatted(style.month(.abbreviated)) ?? tiret
    }

    /// Une chaîne ISO servie, lue à UNE règle, celle du serveur et du client généré (#603) :
    /// - un JOUR seul (« 2026-04-10 ») est minuit UTC, comme `new Date(d)` du site ;
    /// - un horodatage passe par `TranscodeurDates`, la lecture des champs `date-time` : avec
    ///   `Z` ou un décalage, absolu ; SANS fuseau, UTC — l'heure de la base, à laquelle le
    ///   serveur ajoute `Z` dans toute réponse (`reponse_utc.py`, coprofirst v3.149.3), comme
    ///   l'Android lit le client. Jamais l'heure de Paris : une chaîne nue lue ici et par le
    ///   client donnerait deux instants.
    static func lire(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        if iso.count == 10 { return analyser(iso, motif: "yyyy-MM-dd", fuseau: .gmt) }
        return try? TranscodeurDates().decode(iso)
    }

    private static func analyser(_ texte: String, motif: String, fuseau: TimeZone) -> Date? {
        let formateur = DateFormatter()
        formateur.locale = posix
        formateur.timeZone = fuseau
        formateur.dateFormat = motif
        return formateur.date(from: texte)
    }
}
