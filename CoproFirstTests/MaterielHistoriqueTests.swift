// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Espace CS › « Matériel & clés », « Qui l'a eu » (#935, coprofirst#4436) : chaque emprunt fini dit le jour ET
// l'heure de Paris de la prise et du retour, puis qui a enregistré le retour ou la perte quand ce n'est pas
// l'emprunteur. Les heures attendues sont ÉCRITES, depuis des instants UTC : un fuseau de travers se verrait.

private let residence = Installation(
    adresse: URL(string: "https://historique.test")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

private func passages() throws -> [Int: String] {
    let lignes = try #require(try FixturesMateriel.lus().historiques[2])
    return Dictionary(uniqueKeysWithValues: lignes.map { ($0.id, $0.passage) })
}

@Test func quiLAEuDitLHeureEtQuiAEnregistre() throws {
    let passages = try passages()
    let point = Separateur.point
    // Rendu par un autre que l'emprunteur : l'heure d'hiver de Paris, et qui a enregistré le retour.
    #expect(
        passages[26]
            == "Sacha Témoin (Jardinier), du 30 déc. 2026, 11:05 au 31 déc. 2026, 09:12" + point
            + "retour enregistré par Camille EXEMPLE")
    // Perdu, noté par un autre.
    #expect(
        passages[25]
            == "Marc Témoin, du 3 nov. 2026, 09:30 au 20 nov. 2026, 18:45" + point + "perdu" + point
            + "noté par Camille EXEMPLE")
    // Rendu par l'emprunteur : rien de plus — à l'heure d'été.
    #expect(passages[20] == "Lucie EXEMPLE, du 11 oct. 2026, 11:00 au 12 oct. 2026, 20:00")
    // Le compte n'existe plus : personne à nommer.
    #expect(passages[19] == "Personne effacée, du 1 févr. 2026, 10:00 au 20 févr. 2026, 10:00" + point + "perdu")
}

@Test func unAuteurVideNeSeDitPas() {
    let pris = Date(timeIntervalSince1970: 1_798_625_100)  // 30 déc. 2026, 10:05 UTC
    var ligne = Detention(id: 1, nom: "Lucie EXEMPLE", prisLe: pris, renduLe: pris.addingTimeInterval(3600))
    let seule = "Lucie EXEMPLE, du 30 déc. 2026, 11:05 au 30 déc. 2026, 12:05"
    ligne.renduParNom = ""
    #expect(ligne.passage == seule)
    ligne.renduParNom = nil
    #expect(ligne.passage == seule)
    ligne.renduParNom = "Marc Témoin"
    #expect(ligne.passage == seule + Separateur.point + "retour enregistré par Marc Témoin")
    #expect(Langue.texte("retour enregistré par \("Marc Témoin")", dans: .en) == "return recorded by Marc Témoin")
}

@Test func leFauxServeurNoteQuiClotUnEmprunt() async throws {
    let service = ServiceSimule(delai: .zero)
    // L'exemplaire qu'un autre a en main (n° 21, le prestataire) est déclaré perdu par le lecteur.
    _ = try await service.agir(.perdre(objet: 2, sortie: 21), dans: residence)
    let perdu = try #require(try await service.historique(de: 2, dans: residence).first)
    #expect(perdu.perdu)
    #expect(perdu.renduParNom == "Camille EXEMPLE")
    #expect(perdu.passage.hasSuffix("perdu" + Separateur.point + "noté par Camille EXEMPLE"))
}
