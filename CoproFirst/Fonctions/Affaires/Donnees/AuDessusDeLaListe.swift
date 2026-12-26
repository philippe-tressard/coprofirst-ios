// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que GET /tickets sert AU-DESSUS du plancher (`FixturesDetailAffaire.auDessus`) et que le
/// type généré jette : le nombre de suites (`nombre_suites`, coprofirst#3853) et qui a la main
/// (`a_la_main`, `prestataires_en_main`, coprofirst#4056, #819). Relu dans le corps servi
/// (`CorpsServi.garder`), par numéro.
///
/// Tout vient du SERVEUR, pour ce lecteur : l'app ne recalcule rien. Le jour où le plancher les
/// sert, ils se lisent par le type généré et ce relais se retire (`verifier-fixtures.py` le dira).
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

    /// Les champs d'un dossier, facultatifs (`Relecture`, clés en `snake_case`) : un champ
    /// illisible n'éteint que lui-même.
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let nombreSuites: Tolere<Int>?
        let aLaMain: Tolere<String>?
        let prestatairesEnMain: Tolere<String>?
    }
}
