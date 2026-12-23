// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce qu'un lot (`LotRead`) sert au-dessus du plancher, relu dans le corps servi (contrat 4.1.0, coprofirst#3959,
/// #761) : le nom que les résidents emploient, et la mention de l'état descriptif, qui fait foi. Absents, vides ou
/// d'une installation antérieure : aucune ligne.
struct LotServiAuDessus: Decodable, Sendable {
    let id: Int?
    let nomCourant: String?
    let designationReglement: String?

    func completer(_ lot: LotDuCompte) -> LotDuCompte {
        var lu = lot
        lu.nomCourant = nomCourant?.nulSiVide
        lu.designationReglement = designationReglement?.nulSiVide
        return lu
    }

    /// Celui d'une fiche du conseil, où le lot est imbriqué.
    static func deLaFiche(corps: Data?) -> LotServiAuDessus? {
        Relecture.auDessusDuPlancher(Fiche.self, corps: corps)?.lot
    }

    private struct Fiche: Decodable { let lot: LotServiAuDessus? }
}

extension LotDuCompte {
    /// Une liste de lots servie, et ce que son corps dit au-dessus du plancher — le MÊME branchement pour Mes lots,
    /// les lots du conseil et l'API simulée.
    static func lus(_ servis: [Components.Schemas.LotRead], corps: Data?) -> [LotDuCompte] {
        let relus = Relecture.auDessusDuPlancher([LotServiAuDessus].self, corps: corps) ?? []
        let parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
        return servis.map(LotDuCompte.init).map { parId[$0.id]?.completer($0) ?? $0 }
    }
}
