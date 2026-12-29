// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que GET /tickets sert hors du type généré (`LUS_UN_A_UN`, #727) : le nombre de suites (`nombre_suites`, coprofirst#3853) et qui a la main
/// (`a_la_main`, `prestataires_en_main`, coprofirst#4056, #819), et le stand-by, servi au-dessus du
/// plancher (`stand_by_reprise`, contrat 4.40.0, coprofirst#4298, #879). Relu dans le corps servi
/// (`CorpsServi.garder`), par numéro.
///
/// Tout vient du SERVEUR, pour ce lecteur : l'app ne recalcule rien. Le plancher sert les premiers ; ils
/// restent lus ici pour qu'un champ illisible ne fasse pas échouer toute la liste.
struct AuDessusDeLaListe: Sendable {
    private let parId: [Int: Champs]

    /// Le corps de la liste servie ; `nil`, illisible ou d'une installation antérieure : rien.
    init(corps: Data?) {
        let relus = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
    }

    /// Le nombre de suites servi pour le dossier `id` ; 0 s'il ne l'est pas.
    func nombre(_ id: Int) -> Int { parId[id]?.nombreSuites?.valeur ?? 0 }

    /// Qui a la main sur `ticket` ; `nil` s'il n'est pas servi.
    func quiALaMain(_ ticket: Components.Schemas.TicketRead) -> QuiALaMain? {
        let lu = parId[ticket.id]
        return QuiALaMain(
            mot: lu?.aLaMain?.valeur, prestataires: lu?.prestatairesEnMain?.valeur,
            statut: ticket.statut, suivi: ticket.suiviActualite,
            fusionnee: ticket.fusionnee ?? false)
    }

    /// Le jour de reprise d'un dossier en stand-by ; `nil` hors d'une pause, ou non servi.
    func standBy(_ id: Int) -> String? { parId[id]?.standByReprise?.valeur }

    /// Le même champ, dans le corps d'UN dossier (GET /tickets/{id}), que lit sa fiche.
    static func standBy(duDossier corps: Data?) -> String? {
        Relecture.auDessusDuPlancher(Champs.self, corps: corps)?.standByReprise?.valeur
    }

    /// L'instant de la mise « à confirmer » d'UN dossier (`a_confirmer_le`, contrat 4.41.0, #881) ; `nil` s'il
    /// ne l'a pas été, s'il est né ainsi, ou non servi.
    static func aConfirmerLe(duDossier corps: Data?) -> Date? {
        Relecture.auDessusDuPlancher(Champs.self, corps: corps)?.aConfirmerLe?.valeur
    }

    /// Les champs d'un dossier, facultatifs (`Relecture`, clés en `snake_case`) : un champ
    /// illisible n'éteint que lui-même.
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let nombreSuites: Tolere<Int>?
        let aLaMain: Tolere<String>?
        let prestatairesEnMain: Tolere<String>?
        let standByReprise: Tolere<String>?
        let aConfirmerLe: Tolere<Date>?
    }
}
