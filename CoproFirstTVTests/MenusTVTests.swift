// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les menus de la barre (#582) : chaque zone de l'Accueil en entier, rangée par les règles de
// l'iPhone et du site — jamais par des règles propres à la TV.

// MARK: - Ce que la lecture garde

/// La cloche entière reste : le menu Alertes liste les lues aussi ; la tuile de l'Accueil, les
/// non lues seules.
@Test func laClocheEntiereResteEtLaTuileNeGardeQueLesNonLues() throws {
    let fil = try FilSimule.fil()
    #expect(fil.cloche.map(\.id) == [5, 4, 3, 2], "lues et non lues, dans l'ordre servi")
    #expect(fil.alertes.map(\.id) == [5, 4])
    #expect(GrilleDuHall(fil).haut.first == .alertes(fil.alertes))
}

/// Chaque liste de la Communauté est rangée une fois, et sa tête est à la une : l'Accueil et le
/// menu ne peuvent pas diverger.
@Test func laTeteDeChaqueListeEstALaUne() throws {
    let lu = try FilSimule.lecture()
    let communaute = CompositionDuCompte.fil(lu).communaute
    #expect(!communaute.sondages.isEmpty && !communaute.idees.isEmpty && !communaute.annonces.isEmpty)
    #expect(communaute.sondage == communaute.sondages.first)
    #expect(communaute.idee == communaute.idees.first)
    #expect(communaute.annonce == communaute.annonces.first)
    let soutiens = communaute.idees.map(\.soutiens)
    #expect(soutiens == soutiens.sorted(by: >), "de l'idée la plus soutenue à la moins soutenue")
    let ouverts = lu.sondages.filter { !$0.cloture && !$0.archivee }
    #expect(communaute.sondages.count == ouverts.count, "tous les sondages ouverts, aucun clos")
    let enCours = lu.annonces.filter { $0.statut == CompositionDuCompte.annonceEnCours && $0.archivee != true }
    #expect(communaute.annonces.map(\.id) == enCours.sorted { $0.creeLe > $1.creeLe }.map(\.id))
}

// MARK: - Le menu Fil

private func element(_ numero: Int, type: String, il heures: Double, maintenant: Date) -> ElementDuHall {
    ElementDuHall(
        id: "\(type):\(numero)", type: type, registre: .fil, titre: "Élément \(numero)", detail: nil,
        date: maintenant.addingTimeInterval(-heures * 3600), echeance: nil, lieu: nil, photos: [],
        lien: "/fil/\(numero)")
}

/// Jour par jour, du plus récent, au jour de Paris ; dans un jour, l'ordre servi. Les rubriques
/// du filtre, une fois chacune, dans l'ordre où le Fil les sert.
@Test func leMenuFilRangeJourParJourEtFiltreParRubrique() throws {
    let midi = try #require(Chronologie.calendrier.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12)))
    let servis = [
        element(1, type: "ticket_ouvert", il: 1, maintenant: midi),
        element(2, type: "publication", il: 3, maintenant: midi),
        element(3, type: "ticket_ouvert", il: 30, maintenant: midi),
        element(4, type: "publication", il: 0.5, maintenant: midi),
    ]
    let tout = FilDuMenu(servis, rubrique: nil)
    let rubriques = servis.map(\.nature.libelle)
    #expect(tout.rubriques == [rubriques[0], rubriques[1]], "une fois chacune, dans l'ordre servi")
    #expect(tout.jours.count == 2)
    #expect(tout.jours[0].elements.map(\.id) == ["ticket_ouvert:1", "publication:2", "publication:4"], "l'ordre servi")
    #expect(tout.jours[1].elements.map(\.id) == ["ticket_ouvert:3"])
    #expect(tout.jours[0].jour > tout.jours[1].jour, "le jour le plus récent en tête")

    let filtre = FilDuMenu(servis, rubrique: rubriques[1])
    #expect(filtre.jours.flatMap(\.elements).map(\.id) == ["publication:2", "publication:4"])
    #expect(filtre.rubriques == tout.rubriques, "le filtre garde toutes les pastilles")

    let disparue = FilDuMenu(servis.filter { $0.type != "publication" }, rubrique: rubriques[1])
    #expect(disparue.rubrique == nil, "une rubrique que le Fil ne porte plus revient à « Tout »")
    #expect(disparue.jours.flatMap(\.elements).count == 2)
}

// MARK: - Le menu Alertes

/// Les sections de la cloche et sa date, la règle de l'iPhone et du site : au jour de Paris,
/// l'heure seule aujourd'hui et hier ; avant, la date courte.
@Test func lesAlertesSeRangentCommeLaCloche() throws {
    let maintenant = Date.now
    let cloche = try FilSimule.fil().cloche
    let sections = NotificationRecue.sections(cloche, maintenant: maintenant)
    #expect(sections.aujourdhui.map(\.id) == [5, 4])
    #expect(sections.hier.map(\.id) == [3])
    #expect(sections.anciennes.map(\.id) == [2])
    let recente = try #require(cloche.first)
    #expect(recente.quand(maintenant: maintenant) == FormatsDuSite.heure(recente.creeLe))
    let ancienne = try #require(cloche.last)
    #expect(ancienne.quand(maintenant: maintenant) == FormatsDuSite.dateCourte(ancienne.creeLe))
}

// MARK: - La navigation

/// Les menus de la maquette, dans son ordre ; l'inactivité ramène à l'Accueil depuis chacun.
@MainActor @Test func lInactiviteRameneALAccueilDepuisChaqueMenu() {
    #expect(NavigationTV.Onglet.allCases == [.accueil, .alertes, .fil, .communaute, .reglages])
    let navigation = NavigationTV()
    for onglet in NavigationTV.Onglet.allCases {
        navigation.onglet = onglet
        #expect(navigation.carrouselRetenu == (onglet != .accueil), "le carrousel attend hors de l'Accueil")
        navigation.inactif()
        #expect(navigation.onglet == .accueil)
    }
}

/// Un sondage dit ses votes puis sa clôture, avec le mot de l'iPhone.
@Test func unSondageDitSaCloture() {
    let fin = Date(timeIntervalSince1970: 1_797_000_000)
    let sondage = SondageALaUne(id: 1, question: "?", votants: 3, lien: "/sondages/1", clotureLe: fin)
    #expect(EcranDeHall.compteur(sondage) == "3 votes\(Separateur.point)Clôture le \(FormatsDuSite.dateCourte(fin))")
    #expect(EcranDeHall.compteur(SondageALaUne(id: 1, question: "?", votants: 0, lien: "/")) == "0 vote")
    #expect(EcranDeHall.cloture(SondageALaUne(id: 1, question: "?", votants: 0, lien: "/")) == nil, "rien sans date")
}
