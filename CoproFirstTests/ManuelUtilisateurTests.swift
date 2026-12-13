// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le manuel utilisateur dans la langue de l'interface (#554, coprofirst#3339), au chemin que
// publie le serveur (`cheminsDuManuel`, #569).

private let residence = Installation(
    adresse: URL(string: "https://residence.example.com")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

@Test func chaqueLangueDeLAppASonManuel() {
    let chemins = Langue.allCases.map(CheminsDuManuel.chemin)
    #expect(Set(chemins).count == Langue.allCases.count, "deux langues, deux documents")
}

@Test func leManuelSOuvreDansLaLangueDeLInterface() {
    // Un serveur au plancher (contrat 3.5.0) sert le manuel anglais : plus de repli français.
    #expect(ManuelUtilisateur.adresse(de: residence, langue: .en).absoluteString
        == "https://residence.example.com/manuel-utilisateur.en.html")
    #expect(ManuelUtilisateur.adresse(de: residence, langue: .fr).absoluteString
        == "https://residence.example.com/manuel-utilisateur.html")
}
