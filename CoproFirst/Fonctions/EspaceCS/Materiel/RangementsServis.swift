// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Où une fiche se range, tel que SERVI au-dessus du plancher (contrat 4.56.0, coprofirst#4435, #934) :
/// `rangement_lieu`, le périmètre du rangement en clair (« Bât. 2 › Caves », vide quand il n'est pas
/// précisé), et `rangement_perimetre`, ses codes. `ObjetRead` est greffé à la v4.79.0, qui ne les a pas :
/// le type généré les jette, ils se relisent du corps servi (`CorpsServi.garder`) — une liste de fiches,
/// ou LA fiche que rend un ajout, une correction, un geste.
///
/// Une installation antérieure, un corps illisible : rien, et la carte dit le lieu exact seul.
struct RangementsServis: Sendable {
    private let parId: [Int: Champs]

    init(corps: Data?) {
        let relus =
            Relecture.auDessusDuPlancher([Champs].self, corps: corps)
            ?? Relecture.auDessusDuPlancher(Champs.self, corps: corps).map { [$0] } ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
    }

    func lieu(_ id: Int) -> String { parId[id]?.rangementLieu ?? "" }

    func perimetre(_ id: Int) -> [String] { parId[id]?.rangementPerimetre ?? [] }

    /// Les champs d'une fiche, tous facultatifs (`Relecture`, clés en `snake_case`).
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let rangementLieu: String?
        let rangementPerimetre: [String]?
    }
}
