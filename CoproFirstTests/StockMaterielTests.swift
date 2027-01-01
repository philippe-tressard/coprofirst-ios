// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Espace CS › « Matériel & clés », le stock des consommables (#927) et la limite qu'il dit (#939).

private func residence() -> Installation {
    Installation(
        adresse: URL(string: "https://materiel.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)
}

private func fiche(_ repere: String) throws -> ObjetCommun {
    try #require(try FixturesMateriel.lus().objets.first { $0.repere == repere })
}

@MainActor
private func porte() -> (PorteMateriel, AvisDuGeste) {
    let avis = AvisDuGeste()
    return (PorteMateriel(service: ServiceSimule(delai: .zero), installation: residence(), avis: avis), avis)
}

private func phrase(_ geste: () async throws -> some Any) async -> String? {
    do {
        _ = try await geste()
        return nil
    } catch {
        return ErreurService.depuis(error).phrase
    }
}

// MARK: - La carte

@Test func unStockSeConsommeEtNeSePretePas() throws {
    let ampoules = try fiche("S-01")
    #expect(ampoules.gesteDuMoment == .consommer)
    #expect(ampoules.gestesDeLaPlace == [.consommer, .reapprovisionner, .vu])
    #expect(!ampoules.sePrete)
    // Épuisé : plus rien à prendre ni à voir, « Réapprovisionner » reste.
    let piles = try fiche("S-02")
    #expect(piles.gesteDuMoment == nil)
    #expect(piles.gestesDeLaPlace == [.reapprovisionner])
    // Lever ce qu'un autre écran a posé reste permis, et un stock en panne ne se prend pas d'un appui.
    var signale = ampoules
    signale.enPanne = true
    signale.perdus = 1
    #expect(signale.gesteDuMoment == nil)
    #expect(signale.gestesDeLaPlace == [.consommer, .reapprovisionner, .vu, .retrouve, .repare])
    // Une clé garde les siens.
    #expect(try fiche("C-01").gesteDuMoment == .prendre)
}

@Test func lesPastillesDUnStockDisentCeQuIlEnReste() throws {
    let ampoules = try fiche("S-01")
    #expect(ampoules.pastilles == [PastilleObjet(libelle: "12 en stock", badge: "badge-green", nom: "etat")])
    #expect(try fiche("S-02").pastilles == [PastilleObjet(libelle: "Épuisé", badge: "badge-red", nom: "etat")])
}

// MARK: - Les bandeaux

@Test func unBandeauParTypePresentDansLOrdreDuSite() throws {
    let toutes = try FixturesMateriel.lus().objets
    var inconnue = try fiche("C-01")
    inconnue.nature = "badge_visiteur"
    let actifs = [inconnue] + toutes.filter { !$0.archivee }
    let sections = SectionObjets.liste(actifs, archives: toutes.filter(\.archivee))
    #expect(sections.map(\.id) == [.type(.cle), .type(.materiel), .type(.consommable), .autre, .archives])
    #expect(sections.map { $0.objets.count } == [2, 2, 3, 1, 1])
    // Un type inconnu se range sous une phrase, jamais sous son code.
    #expect(TextesMateriel.bandeau(.autre) == ReplisServis.type)
    #expect(SectionObjets.liste(try [fiche("S-01")], archives: []).map(\.id) == [.type(.consommable)])
}

@Test func lesBandeauxArriventPliesEtUnSeulSOuvre() throws {
    let toutes = try FixturesMateriel.lus().objets
    let cle = try fiche("C-01"), stock = try fiche("S-01"), rangee = try fiche("C-09")
    let plusieurs = SectionObjets.liste(toutes.filter { !$0.archivee }, archives: [rangee])
    #expect(SectionObjets.ouverte(plusieurs, .jamais) == nil)
    #expect(SectionObjets.ouverte(plusieurs, .ouvert(.type(.cle))) == .type(.cle))
    #expect(SectionObjets.ouverte(plusieurs, .ouvert(.archives)) == .archives)
    // Un seul type : il s'ouvre, que des Archives l'accompagnent ou non.
    let seul = SectionObjets.liste([cle], archives: [rangee])
    #expect(SectionObjets.ouverte(seul, .jamais) == .type(.cle))
    #expect(SectionObjets.ouverte(seul, .replie) == nil)
    // Un choix qui n'est plus dans la liste ne compte pas ; les Archives seules attendent un toucher.
    let sansArchives = SectionObjets.liste([stock], archives: [])
    #expect(SectionObjets.ouverte(sansArchives, .ouvert(.archives)) == .type(.consommable))
    #expect(SectionObjets.ouverte(SectionObjets.liste([], archives: [rangee]), .jamais) == nil)
}

@MainActor
@Test func unBandeauRemplaceLAutreEtUneFicheNeuveOuvreLeSien() async throws {
    let (porte, _) = porte()
    let etat = EtatMateriel()
    await etat.charger(porte)
    #expect(etat.bandeauOuvert == nil)
    etat.basculer(.type(.cle))
    etat.basculer(.archives)
    #expect(etat.bandeauOuvert == .archives)
    etat.basculer(.archives)
    #expect(etat.bandeauOuvert == nil)
    // Un filtre qui ne laisse qu'un type l'ouvre, même après un repli à la main.
    etat.filtre.nature = .consommable
    #expect(etat.bandeauOuvert == .type(.consommable))
    etat.basculer(.type(.consommable))
    #expect(etat.bandeauOuvert == nil)
    etat.filtre.recherche = "piles"
    #expect(etat.bandeauOuvert == .type(.consommable))
    // La fiche ajoutée se montre, quel que soit le filtre où l'on était.
    var saisie = SaisieObjet(nature: .materiel, rangement: "Local jardin")
    saisie.libelle = "Brouette"
    try await etat.ajouter(saisie, par: porte)
    #expect(etat.filtre == FiltreObjets())
    #expect(etat.bandeauOuvert == .type(.materiel))
    #expect(etat.ouverte == etat.aMontrer)
}

// MARK: - Prendre, réapprovisionner

@MainActor
@Test func onPrendJusquAuDernierPuisOnReapprovisionne() async throws {
    let (porte, avis) = porte()
    let etat = EtatMateriel()
    await etat.charger(porte)
    func piles() throws -> ObjetCommun { try #require(etat.objets?.first { $0.id == 7 }) }

    let annonce = try await etat.soumettre(.reapprovisionner(objet: 7, nombre: 2), par: porte)
    #expect(annonce == "S-02 : 2 en stock")
    #expect(try piles().etat == EtatObjet.disponible.rawValue)
    #expect(try piles().vuParNom != nil)
    #expect(await etat.agir(.consommer(objet: 7), par: porte))
    #expect(avis.texte == "S-02 : il en reste 1")
    // Qui en a pris ne se note pas.
    #expect(try piles().vuParNom == nil)
    #expect(try piles().vuLe != nil)
    #expect(await etat.agir(.consommer(objet: 7), par: porte))
    #expect(avis.texte == "S-02 : le stock est épuisé")
    #expect(try piles().etat == EtatObjet.epuise.rawValue)
    // Un écran en retard : la phrase du serveur.
    #expect(await etat.agir(.consommer(objet: 7), par: porte) == false)
    #expect(avis.texte == "Le stock est épuisé : rafraîchissez la page.")
}

@Test func leFauxServeurRefuseCommeLeVrai() async throws {
    let service = ServiceSimule(delai: .zero)
    let residence = residence()
    func refus(_ geste: GesteObjet) async -> String? { await phrase { try await service.agir(geste, dans: residence) } }
    #expect(await refus(.reapprovisionner(objet: 8, nombre: 10)) == "La quantité va de 0 à 999.")
    #expect(await refus(.reapprovisionner(objet: 8, nombre: 9)) == nil)
    #expect(await refus(.consommer(objet: 1)) == "Cette fiche n'est pas un stock de consommables.")
    #expect(await refus(.reapprovisionner(objet: 1, nombre: 1)) == "Cette fiche n'est pas un stock de consommables.")
    let rendu = "Un consommable ne se rend pas : prenez-le dans le stock."
    #expect(await refus(.prendre(objet: 6, de: nil)) == rendu)
    #expect(await refus(.perdre(objet: 6, sortie: nil)) == rendu)
    #expect(await refus(.panne(objet: 6, true)) == "Un consommable ne tombe pas en panne : corrigez son stock.")
    #expect(await refus(.panne(objet: 6, false)) == nil, "lever une panne reste permis")
}

@Test func prendreNEnvoieRienEtReapprovisionnerCeQuOnAjoute() async throws {
    let json = #"""
        {"id": 6, "nature": "consommable", "repere": "S-01", "libelle": "Ampoules E27", "quantite": 11, "perdus": 0,
         "disponibles": 11, "etat": "disponible", "a_verifier": false, "perimetre_cible": [], "ouvre_libelle": "",
         "en_panne": false, "archivee": false, "rangement": "Local ménage", "rangement_lieu": "",
         "photos_urls": [], "cree_le": "2026-05-04T09:00:00Z", "sorties": []}
        """#
    let serveur = ServeurParMethode([
        "POST /materiel/6/consommer": (.ok, json), "POST /materiel/6/reapprovisionner": (.ok, json),
    ])
    let service = ServiceAPI(transport: { _ in serveur })
    let objet = try await service.agir(.consommer(objet: 6), dans: residence())
    #expect(serveur.corps(de: "POST /materiel/6/consommer") == nil, "aucun corps")
    #expect(AnnonceObjet.phrase(.consommer(objet: 6), rendu: objet) == "S-01 : il en reste 11")
    _ = try await service.agir(.reapprovisionner(objet: 6, nombre: 20), dans: residence())
    let corps = try #require(serveur.corps(de: "POST /materiel/6/reapprovisionner"))
    let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Int])
    #expect(envoye == ["nombre": 20], "ce qu'on ajoute, jamais le nouveau total")
}

// MARK: - La limite se dit (#939)

@Test func laLimiteNeSeDitQuAuDela() {
    var saisie = SaisieStock(enStock: 990, nombre: 20)
    #expect(SaisieStock.limite == LimitesMateriel.quantiteMax)
    #expect(saisie.tropGrand)
    #expect(saisie.ajout == nil)
    #expect(TextesStock.limite(saisie.max) == "9 au plus : un stock ne dépasse pas 999 pièces.")
    saisie.nombre = 9
    #expect(!saisie.tropGrand)
    #expect(saisie.ajout == 9)
    // Rien d'écrit, ou zéro : rien ne part, et rien ne se reproche.
    for nombre in [nil, 0] {
        saisie.nombre = nombre
        #expect(!saisie.tropGrand)
        #expect(saisie.ajout == nil)
    }
    #expect(SaisieStock(enStock: 999, nombre: 1).tropGrand, "plein : plus rien ne s'ajoute")
}

@Test(arguments: [
    ("", nil), ("  ", nil), ("12", 12), (" 12 ", 12), ("1,5", nil), ("-3", nil), ("douze", nil),
    ("99999999999999999999999", Int.max),
])
func unChampDeNombreNeLitQuUnEntier(texte: String, lu: Int?) {
    #expect(SaisieStock.lire(texte) == lu)
}

// MARK: - La fiche d'un stock se corrige

@Test func leTotalDUnStockSeRecompte() throws {
    let ampoules = try fiche("S-01")
    var saisie = SaisieObjet(ampoules)
    #expect(saisie.natureConnue == .consommable)
    #expect(saisie.quantiteEcrite == 12)
    saisie.quantiteEcrite = nil
    #expect(saisie.incomplete(correction: true), "le champ vidé ne part pas")
    saisie.quantiteEcrite = 1000
    #expect(saisie.incomplete(correction: true))
    saisie.quantiteEcrite = 0
    #expect(!saisie.incomplete(correction: true), "recompté, il peut être vide")
    #expect(saisie.correction(de: ampoules).quantite == 0)
    // Une fiche NEUVE de stock se crée sur le site.
    #expect(NatureObjet.creables == [.cle, .materiel])
}
