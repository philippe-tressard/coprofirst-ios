// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le nombre de suites de chaque dossier de GET /tickets (`TicketRead.nombre_suites`,
/// coprofirst#3853), servi AU-DESSUS du plancher (`FixturesDetailAffaire.auDessus`) : le type
/// généré le jette, il se relit dans le corps servi (`CorpsServi.garder`), par numéro.
///
/// Le compte est celui du SERVEUR, pour ce lecteur (`utils/nombre_suites`) : l'app ne le
/// recalcule pas. Le jour où le plancher le sert, il se lit par le type généré et ce relais se
/// retire (`verifier-fixtures.py` le dira).
struct SuitesServies: Sendable {
    private let parId: [Int: Int]

    /// Le corps de la liste servie ; `nil`, illisible ou d'une installation antérieure : aucun
    /// compte, aucune pastille.
    init(corps: Data?) {
        let relus = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.flatMap { id in lu.nombreSuites?.valeur.map { (id, $0) } } },
            uniquingKeysWith: { premier, _ in premier })
    }

    /// Le nombre servi pour le dossier `id` ; 0 s'il ne l'est pas.
    func nombre(_ id: Int) -> Int { parId[id] ?? 0 }

    /// Le champ d'un dossier, facultatif (`Relecture`, clés en `snake_case`) : un compte
    /// illisible n'éteint que lui-même.
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let nombreSuites: Tolere<Int>?
    }
}
