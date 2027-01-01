// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le parc des badges se plie par porteur (#929, `parc-acces.ts` et `badges-par-porteur.spec.ts` du site).
// Ici les règles, hors des vues ; l'écran : `BadgesParPorteurUITests`.

private func acces(
    _ type: TypeAcces, _ numero: Int, _ nom: String, rang: Int, porteur: Int? = nil, lot: String? = "Logement 12"
) -> AccesDuParc {
    AccesDuParc(
        type: type, numero: numero, code: "\(type == .vigik ? "V" : "T")-000\(numero)", porteurNom: nom,
        porteurRang: rang, porteurId: porteur, lotLibelle: lot, statut: "actif", chezLocataire: false)
}

/// Servi dans le désordre : le stock et une télécommande d'Alix avant ses badges.
private let parc = [
    acces(.telecommande, 1, "Alix EXEMPLE", rang: 1, porteur: 12),
    acces(.vigik, 4, "En stock", rang: 2, lot: nil),
    acces(.telecommande, 5, "—", rang: 2),
    acces(.vigik, 1, "Alix EXEMPLE", rang: 1, porteur: 12),
    acces(.vigik, 2, "Basile FICTIF", rang: 0, porteur: 13),
    acces(.vigik, 3, "Alix EXEMPLE", rang: 1, porteur: 12),
]

@Suite struct GroupesDuParcTests {
    @Test func unGroupeParNomAuRangServiEtLeStockALaFin() {
        #expect(GroupeDuParc.par(parc).map(\.nom) == ["Basile FICTIF", "Alix EXEMPLE", "—", "En stock"])
        #expect(GroupeDuParc.par(parc.reversed()).map(\.nom) == ["Basile FICTIF", "Alix EXEMPLE", "—", "En stock"])
        #expect(GroupeDuParc.par([]).isEmpty)
    }

    /// Les badges PUIS les télécommandes, même identifiant compris : le type et le numéro font l'accès.
    @Test func lesBadgesPuisLesTelecommandes() {
        let alix = GroupeDuParc.par(parc)[1]
        #expect(alix.acces.map(\.id) == ["vigik-1", "vigik-3", "telecommande-1"])
    }

    @Test func unNomInconnuSeDit() {
        #expect(GroupeDuParc.par(parc).map(\.titre)
            == ["Basile FICTIF", "Alix EXEMPLE", TextesBadgesCS.porteurNonRenseigne, "En stock"])
        #expect(Langue.texte("Porteur non renseigné", dans: .en) == "Holder not recorded")
        #expect(GroupeDuParc.par(parc).map(\.nomme) == [true, true, false, true], "son tiret ne se redit pas dessous")
    }

    /// Sans clé servie (serveur d'avant le contrat 4.55.0), le nom AFFICHÉ fait le groupe : deux homonymes
    /// partagent une ligne, un couple et l'un des deux seul sont deux porteurs. Avec la clé : `ParcParCleTests`.
    @Test func leNomAfficheFaitLeGroupe() {
        let groupes = GroupeDuParc.par([
            acces(.vigik, 1, "Alix EXEMPLE", rang: 1, porteur: 12),
            acces(.vigik, 2, "Alix EXEMPLE, Basile FICTIF", rang: 1, porteur: 12),
            acces(.vigik, 3, "Alix EXEMPLE", rang: 2, porteur: 14),
        ])
        #expect(groupes.map { $0.acces.map(\.numero) } == [[1, 3], [2]])
    }

    /// L'API simulée, telle que le serveur la sert : aucun accès ne se perd en route.
    @Test func leParcSimuleSeRangeEnEntier() throws {
        let servi = try FixturesBadgesCS.parcLu()
        let groupes = GroupeDuParc.par(servi)
        #expect(Set(groupes.flatMap(\.acces)) == Set(servi))
        #expect(groupes.last?.nom == "En stock")
    }
}

@Suite struct PliDuParcTests {
    /// Le NOM du porteur ouvert : la clé qui l'ouvre est interne (#937).
    private func ouvert(_ pli: PliDuParc) -> String? {
        let groupes = pli.groupes(parc)
        return pli.ouvert(groupes).flatMap { cle in groupes.first { $0.cle == cle }?.nom }
    }

    private func toucher(_ nom: String, _ pli: inout PliDuParc) throws {
        let groupes = pli.groupes(parc)
        pli.basculer(try #require(groupes.first { $0.nom == nom }), parmi: groupes)
    }

    @Test func toutEstReplieALArrivee() { #expect(ouvert(PliDuParc()) == nil) }

    @Test func unSeulPorteurALaFois() throws {
        var pli = PliDuParc()
        try toucher("Alix EXEMPLE", &pli)
        #expect(ouvert(pli) == "Alix EXEMPLE")
        try toucher("Basile FICTIF", &pli)
        #expect(ouvert(pli) == "Basile FICTIF")
        try toucher("Basile FICTIF", &pli)
        #expect(ouvert(pli) == nil)
    }

    /// Seul à répondre, il s'ouvre ; replié à la main, il se rouvre à la recherche suivante.
    @Test func leSeulARepondreSOuvre() throws {
        var pli = PliDuParc()
        pli.recherche = "t-0001"
        #expect(ouvert(pli) == "Alix EXEMPLE")
        #expect(pli.groupes(parc).map { $0.acces.map(\.id) } == [["telecommande-1"]], "ce qui répond, et lui seul")
        try toucher("Alix EXEMPLE", &pli)
        #expect(ouvert(pli) == nil)
        pli.recherche = "v-0003"
        #expect(ouvert(pli) == "Alix EXEMPLE")
    }

    /// Le type rouvre de même ; le retoucher sans le changer ne rouvre rien.
    @Test func leFiltreDeTypeCompteCommeUneRecherche() throws {
        var pli = PliDuParc()
        pli.recherche = "alix"
        try toucher("Alix EXEMPLE", &pli)
        pli.type = nil
        #expect(ouvert(pli) == nil)
        pli.type = .telecommande
        #expect(ouvert(pli) == "Alix EXEMPLE")
        #expect(pli.groupes(parc).flatMap(\.acces).map(\.type) == [.telecommande])
    }

    /// Un porteur ouvert qu'un filtre écarte se retrouve ouvert quand il revient.
    @Test func lePorteurOuvertSurvitAuFiltre() throws {
        var pli = PliDuParc()
        try toucher("Basile FICTIF", &pli)
        pli.type = .telecommande
        #expect(ouvert(pli) == nil)
        pli.type = nil
        #expect(ouvert(pli) == "Basile FICTIF")
    }

    /// Ce que la ligne DIT se cherche : le porteur que personne ne connaît répond à ses mots, pas au tiret servi.
    @Test func lePorteurNonRenseigneSeChercheSousSonNom() {
        var pli = PliDuParc()
        pli.recherche = "non renseigné"
        #expect(pli.groupes(parc).map(\.nom) == ["—"])
        #expect(ouvert(pli) == "—", "seul à répondre : ouvert")
        pli.recherche = "renseigné t-0005"
        #expect(pli.groupes(parc).flatMap(\.acces).map(\.id) == ["telecommande-5"])
    }

    @Test func rienNeRepondRienNeSOuvre() {
        var pli = PliDuParc()
        pli.recherche = "introuvable"
        #expect(pli.groupes(parc).isEmpty)
        #expect(ouvert(pli) == nil)
    }
}
