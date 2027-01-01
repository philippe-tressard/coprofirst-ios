// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le faux serveur juge le jour à SON horloge (`ServiceSimule.maintenant`, #941), jamais à celle du
// poste (#942) : une réponse simulée datée une fois pour toutes vieillit, et un essai qui joue un
// geste dessus changerait de résultat avec le temps. Ici l'horloge est posée, avant et loin.

private func residence() -> Installation {
    Installation(
        adresse: URL(string: "https://horloge.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)
}

private func service(au jour: String) throws -> (ServiceSimule, Date) {
    let instant = try #require(FormatsDuSite.lire(jour))
    return (ServiceSimule(delai: .zero, horloge: { instant }), instant)
}

/// M-01 n'a jamais été vue, et sa fiche simulée date du 02/03/2026 : la tournée la demande un an après,
/// à l'horloge du faux serveur. Jugée au jour du poste, elle passait « à vérifier » le 02/03/2027, sur
/// tout geste qui la laisse à sa place.
@Test(arguments: [("2026-06-01T10:00:00Z", false), ("2030-01-01T10:00:00Z", true)])
func laTourneeSeJugeALHorlogeDuFauxServeur(jour: String, attendue: Bool) async throws {
    let (service, instant) = try service(au: jour)
    let reparee = try await service.agir(.panne(objet: 3, false), dans: residence())
    #expect(reparee.repere == "M-01" && reparee.disponibles == 1)
    #expect(reparee.aVerifier == attendue)
    // « Vu » : à l'instant de la même horloge — sans quoi la fiche resterait à vérifier sitôt vue.
    let vue = try await service.agir(.vu(objet: 3), dans: residence())
    #expect(vue.vuLe == instant && !vue.aVerifier)
}

/// Chaque instant qu'un geste pose vient de la même horloge : la création, la prise, son retour proposé.
@Test func lesInstantsDUnGesteSontCeuxDeLHorloge() async throws {
    let (service, instant) = try service(au: "2030-01-01T10:00:00Z")
    var saisie = SaisieObjet()
    saisie.libelle = "Cave commune"
    saisie.rangement = "Boîte à clés du local vélos, crochet 5"
    let creee = try await service.ajouter(saisie, dans: residence())
    #expect(creee.creeLe == instant && !creee.aVerifier)
    let prise = try await service.agir(.prendre(objet: creee.id, de: nil), dans: residence())
    let mienne = try #require(prise.mien)
    #expect(mienne.prisLe == instant)
    #expect(mienne.retourPrevu == FormatsDuSite.jourISO(RetourPropose.jour(depuis: instant)))
    let rendue = try await service.agir(.rendre(sortie: mienne.id), dans: residence())
    #expect(rendue.derniere?.renduLe == instant)
}
