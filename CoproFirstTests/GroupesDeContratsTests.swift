// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

@testable import CoproFirst
import Testing

// Les contrats de l'onglet Contrats, groupés par équipement (`groupesParEquipement` du site) :
// rangés UNE fois, à la réception des données, et plus à chaque évaluation du corps (#608).

private func contrat(_ id: Int, _ equipement: String, visite: String? = nil) -> Contrat {
    Contrat(
        id: id, prestataireId: 1, libelle: "Contrat \(id)", typeEquipement: equipement, dateDebut: "2024-01-01",
        prochaineVisite: visite)
}

@Test func lesContratsSeGroupentALaReception() {
    let donnees = DonneesPrestataires(
        prestataires: [],
        contrats: [
            contrat(1, "chaudiere", visite: "2027-03-01"), contrat(2, "ascenseur", visite: "2027-05-01"),
            contrat(3, "ascenseur", visite: "2027-01-01"), contrat(4, "zz-inconnu"), contrat(5, "aaa-inconnu"),
            contrat(6, "ascenseur"),
        ],
        equipements: [
            Equipement(code: "chaudiere", libelle: "Chaudière", ordre: 2),
            Equipement(code: "ascenseur", libelle: "Ascenseur", ordre: 1),
        ])
    #expect(
        donnees.groupesDeContrats.map(\.code) == ["ascenseur", "chaudiere", "aaa-inconnu", "zz-inconnu"],
        "l'ordre servi des équipements, puis l'alphabet des libellés (le code brut d'un inconnu)")
    #expect(
        donnees.groupesDeContrats.first?.contrats.map(\.id) == [3, 2, 6],
        "la visite la plus proche d'abord, sans échéance à la fin")
}

@Test func sansContratAucunGroupe() {
    let donnees = DonneesPrestataires(prestataires: [], contrats: [], equipements: [])
    #expect(donnees.groupesDeContrats.isEmpty)
}
