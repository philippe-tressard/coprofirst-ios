// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le manuel utilisateur dans la langue de l'interface (#554, coprofirst#3339).

private func residence(contrat: String?) -> Installation {
    Installation(
        adresse: URL(string: "https://residence.example.com")!, nom: "Résidence", aUnLogo: false,
        versionContrat: contrat)
}

@Test func chaqueLangueDeLAppASonManuel() {
    let chemins = Langue.allCases.map(ManuelUtilisateur.chemin)
    #expect(Set(chemins).count == Langue.allCases.count, "deux langues, deux documents")
    #expect(ManuelUtilisateur.chemin(.fr) == "manuel-utilisateur.html", "le français, à l'adresse d'avant")
    #expect(ManuelUtilisateur.chemin(.en) == "manuel-utilisateur.en.html", "CHEMINS_DU_MANUEL du serveur")
}

@Test func leManuelAnglaisSOuvreQuandLInstallationLeSert() {
    let servi = residence(contrat: VersionContrat.manuelAnglais.description)
    #expect(ManuelUtilisateur.adresse(de: servi, langue: .en).absoluteString
        == "https://residence.example.com/manuel-utilisateur.en.html")
    #expect(ManuelUtilisateur.adresse(de: servi, langue: .fr).absoluteString
        == "https://residence.example.com/manuel-utilisateur.html")
}

@Test func unServeurPlusAncienGardeLeManuelFrancais() {
    // 3.4.0 : servi par v3.146.0, qui n'a pas le manuel anglais (et par v3.147.0, qui l'a).
    for contrat in ["3.4.0", VersionContrat.plancher.description, nil] {
        #expect(ManuelUtilisateur.adresse(de: residence(contrat: contrat), langue: .en).lastPathComponent
            == "manuel-utilisateur.html", "contrat \(contrat ?? "absent") : l'adresse anglaise rendrait 404")
    }
}
