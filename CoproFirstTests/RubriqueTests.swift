// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Les rubriques d'une page à onglets (#905, coprofirst#4363) : le `groupe` du site, lu de la table générée, range
// les onglets d'une barre — la règle de `BarreOnglets.svelte`, sur ce que le compte ouvre et que l'app porte.

private let conseil = DroitsOnglet(roles: ["conseil_syndical"], role: nil, statut: nil, estModerateur: true)

private func onglet(_ id: String, _ rubrique: String? = nil) -> OngletDuSite {
    OngletDuSite(id: id, libelle: id.capitalized, reserve: nil, ouvertOperateur: false, rubrique: rubrique)
}

@MainActor
@Test func lEspaceCSSeRangeEnQuatreRubriquesDansLOrdreDuSite() {
    let rubriques = Rubrique.de(OngletsDuSite.ouverts(page: "espace-cs", droits: conseil))
    #expect(rubriques.map(\.nom) == ["À traiter", "Lots & occupants", "Accès & matériel", "Conseil"])
    #expect(
        rubriques.map(\.id) == [
            "validations.courriels", "fiches.baux.plan-lots", "badges.materiel", "reporting.annonces-hall.annuaire",
        ])
    #expect(rubriques.map(\.deplie) == [true, true, true, true])
}

/// Un onglet derrière une porte que l'installation ne sert pas quitte sa rubrique, qui garde les autres.
@MainActor
@Test func uneRubriqueGardeCeQueLInstallationSert() {
    var page = EspaceCSView.page
    page.portes = ["materiel": VersionContrat(5, 0, 0)]
    let ancienne = Installation(
        adresse: URL(string: "https://rubriques.test")!, nom: "Résidence", aUnLogo: false, versionContrat: "4.99.0")
    let barre = page.servis(OngletsDuSite.ouverts(page: "espace-cs", droits: conseil), par: ancienne)
    #expect(Rubrique.de(barre).first { $0.nom == "Accès & matériel" }?.id == "badges")
}

@Test func unePageSansRubriqueOuAUneSeuleGardeSaSeuleRangee() {
    #expect(Rubrique.de([onglet("a"), onglet("b")]).isEmpty)
    #expect(Rubrique.de([onglet("a", "X"), onglet("b", "X")]).isEmpty, "une rubrique seule ne se montre pas")
    #expect(Rubrique.de([]).isEmpty)
}

/// « Sur le site », que l'app ajoute sans rubrique, en est une à lui seul : sa rangée redirait son nom.
@Test func unOngletSansRubriqueEnTientLieu() {
    let rubriques = Rubrique.de([onglet("a", "X"), onglet("b", "X"), onglet("c", "Y"), .surLeSite])
    #expect(rubriques.map(\.nom) == ["X", "Y", OngletDuSite.surLeSite.libelle])
    #expect(rubriques.map(\.deplie) == [true, true, false])
    #expect(rubriques.map(\.id) == ["a.b", "c", "sur-le-site"])
    // Un onglet sans rubrique qui porte le nom de la rubrique d'avant ne s'y fond pas, ni elle en lui.
    let homonymes = Rubrique.de([onglet("x", "X"), onglet("X"), onglet("y", "X")])
    #expect(homonymes.map(\.id) == ["x", "X", "y"])
}

/// Le Paramétrage, que l'app ne porte qu'en partie : les rubriques de ses onglets inscrits, puis « Sur le site ».
@MainActor
@Test func leParametrageRangeSesOngletsInscritsPuisSurLeSite() {
    let admin = DroitsOnglet(roles: ["admin"], role: nil, statut: nil, estModerateur: true)
    let ouverts = OngletsDuSite.ouverts(page: "admin", droits: admin)
    let barre = ouverts.filter { OngletsAdmin.ecrans[$0.id] != nil } + [.surLeSite]
    let rubriques = Rubrique.de(barre)
    #expect(rubriques.count > 1)
    #expect(rubriques.last?.id == "sur-le-site")
    #expect(rubriques.flatMap(\.onglets) == barre, "aucun onglet perdu ni déplacé")
    // Chaque rubrique porte le nom que le site donne à ses onglets.
    for rubrique in rubriques.dropLast() {
        #expect(rubrique.onglets.map(\.rubrique) == rubrique.onglets.map { _ in rubrique.nom })
    }
}

/// La table générée : les onglets d'une rubrique se suivent (le générateur arrête sinon), et tout l'Espace CS en a une.
@Test func lesOngletsDUneRubriqueSeSuiventDansLaTable() {
    for (page, onglets) in OngletsDuSite.parPage {
        var vues: [String] = []
        for nom in onglets.compactMap(\.rubrique) where vues.last != nom {
            #expect(!vues.contains(nom), "\(page) : la rubrique « \(nom) » en deux morceaux")
            vues.append(nom)
        }
    }
    #expect(OngletsDuSite.parPage["espace-cs"]?.filter { $0.rubrique == nil }.map(\.id) == [])
}

/// Un onglet demandé qui n'est pas dans la barre laisse le premier de SA rubrique (`BarreOnglets.svelte`), sinon
/// le premier de la barre. Sur l'acteur principal : `actif` est une fonction de la vue.
@MainActor
@Test func unOngletRefuseRameneDansSaRubrique() {
    let page = [onglet("a", "X"), onglet("b", "Y"), onglet("c", "Y"), onglet("d", "Z")]
    let barre = [page[0], page[2], page[3]]
    #expect(CadreAOnglets.actif("b", dans: barre, page: page)?.id == "c")
    #expect(CadreAOnglets.actif("inconnu", dans: barre, page: page)?.id == "a")
    #expect(CadreAOnglets.actif(nil, dans: barre, page: page)?.id == "a")
    let sansY = [page[0], page[3]]
    #expect(CadreAOnglets.actif("b", dans: sansY, page: page)?.id == "a", "sa rubrique est fermée à ce compte")
    #expect(CadreAOnglets.actif("d", dans: barre, page: page)?.id == "d")
    #expect(CadreAOnglets.actif("b", dans: [], page: page) == nil)
}
