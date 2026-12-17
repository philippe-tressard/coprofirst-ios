// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Les contrats d'un équipement, dans l'onglet Contrats (`groupesParEquipement` du site).
struct GroupeDeContrats: Hashable, Sendable {
    let code: String
    let contrats: [Contrat]

    /// L'ordre des équipements servis, puis l'alphabet de leurs libellés ; dans chaque groupe,
    /// la visite la plus proche d'abord. Rangé une fois, à la réception des données (#608).
    static func ranges(_ contrats: [Contrat], equipements: [Equipement]) -> [GroupeDeContrats] {
        var parCode: [String: [Contrat]] = [:]
        for contrat in contrats {
            // L'équipement tel que le contrat le porte : le repli du site sur la
            // spécialité du prestataire (`typeEquipementDuContrat`) n'est pas recopié.
            parCode[contrat.typeEquipement, default: []].append(contrat)
        }
        let servis = Dictionary(equipements.map { ($0.code, $0) }, uniquingKeysWith: { premier, _ in premier })
        let rang = { (code: String) in servis[code]?.ordre ?? Int.max }
        let libelle = { (code: String) in servis[code]?.libelle ?? code }
        return parCode.keys
            .sorted { rang($0) != rang($1) ? rang($0) < rang($1) : libelle($0) < libelle($1) }
            .map { code in
                let ranges = parCode[code, default: []].sorted(by: LibellesPrestataires.parEcheance)
                return GroupeDeContrats(code: code, contrats: ranges)
            }
    }
}
