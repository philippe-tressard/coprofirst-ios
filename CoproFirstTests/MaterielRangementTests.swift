// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Espace CS › « Matériel & clés », le périmètre du rangement à côté du lieu exact (#934,
// coprofirst#4435, au plancher depuis v4.92.3, #946) : ils se lisent sur CHAQUE route qui rend une fiche, et le
// périmètre part quand il a changé.

private let residence = Installation(
    adresse: URL(string: "https://rangement.test")!, nom: "Résidence", aUnLogo: false,
    versionContrat: VersionContrat.plancher.description)

/// Une clé telle que le serveur la sert, son périmètre précisé ou non.
private func servie(
    _ id: Int, rangement: String = #""rangement_perimetre": ["bat_a/toit"], "rangement_lieu": "Bât. A › Toit","#
) -> String {
    """
    {"id": \(id), "nature": "cle", "repere": "C-0\(id)", "libelle": "Local technique", "quantite": 1, "perdus": 0,
     "disponibles": 1, "etat": "disponible", "a_verifier": false, "ouvre_libelle": "", "en_panne": false,
     "archivee": false, \(rangement) "rangement": "Crochet 2", "cree_le": "2025-06-12T08:35:00Z", "sorties": []}
    """
}

private func envoye(_ serveur: ServeurParMethode, _ route: String) throws -> [String: Any] {
    let corps = try #require(serveur.corps(de: route))
    return try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
}

private func toit() throws -> ObjetCommun {
    try #require(try FixturesMateriel.lus().objets.first { $0.repere == "C-01" })
}

// MARK: - Ce qui se lit

@Test func laListeLitOuChaqueFicheSeRange() async throws {
    let liste = "[\(servie(1)), \(servie(2, rangement: #""rangement_perimetre": [], "rangement_lieu": "","#))]"
    let serveur = ServeurParMethode(["GET /materiel": (.ok, liste), "GET /materiel/archives": (.ok, liste)])
    let service = ServiceAPI(transport: { _ in serveur })
    for archives in [false, true] {
        let fiches = try await service.objets(residence, archives: archives)
        #expect(fiches.map(\.rangementLieu) == ["Bât. A › Toit", ""])
        #expect(fiches.map(\.rangementPerimetre) == [["bat_a/toit"], []])
        // « Bât. A › Toit — Crochet 2 », et le lieu exact seul quand le périmètre n'est pas dit.
        #expect(fiches.map(\.ouSeRange) == ["Bât. A › Toit" + Separateur.tiret + "Crochet 2", "Crochet 2"])
    }
}

@Test func chaqueRouteQuiRendUneFicheGardeOuElleSeRange() async throws {
    let serveur = ServeurParMethode([
        "POST /materiel/1/vu": (.ok, servie(1)), "POST /materiel/1/prendre": (.ok, servie(1)),
        "PATCH /materiel/1": (.ok, servie(1)), "POST /materiel": (.created, servie(1)),
    ])
    let service = ServiceAPI(transport: { _ in serveur })
    // Un geste REMPLACE la fiche par celle qu'il rend.
    for geste in [GesteObjet.vu(objet: 1), .prendre(objet: 1, de: nil), .panne(objet: 1, true)] {
        #expect(try await service.agir(geste, dans: residence).rangementLieu == "Bât. A › Toit")
    }
    let corrigee = try await service.corriger(1, CorrectionObjet(libelle: "Local"), dans: residence)
    #expect(corrigee.rangementLieu == "Bât. A › Toit")
    #expect(corrigee.rangementPerimetre == ["bat_a/toit"])
    var saisie = SaisieObjet(rangement: "Crochet 2")
    saisie.libelle = "Local technique"
    #expect(try await service.ajouter(saisie, dans: residence).rangementLieu == "Bât. A › Toit")
}

@Test func laRechercheLitLeLieuDuRangement() throws {
    let toutes = try FixturesMateriel.lus().objets
    #expect(FiltreObjets(recherche: "bât. a crochet 1").retenus(toutes).map(\.repere) == ["C-01"])
}

// MARK: - Ce qui part

@Test func laCorrectionEnvoieLePerimetreQuiAChange() async throws {
    let serveur = ServeurParMethode(["PATCH /materiel/1": (.ok, servie(1))])
    let service = ServiceAPI(transport: { _ in serveur })
    let toit = try toit()
    #expect(toit.rangementPerimetre == ["bat_a"])
    var saisie = SaisieObjet(toit)
    #expect(saisie.correction(de: toit).vide, "rien de touché : ni le périmètre ni rien d'autre ne part")

    // Le périmètre change ET la note s'efface : UN corps porte le `null` et la liste.
    saisie.perimetre.codes = ["bat_b", "bat_a/toit"]
    saisie.note = ""
    _ = try await service.corriger(1, saisie.correction(de: toit), dans: residence)
    var corps = try envoye(serveur, "PATCH /materiel/1")
    #expect(corps.keys.sorted() == ["note", "rangement_perimetre"])
    #expect(corps["note"] is NSNull)
    #expect(corps["rangement_perimetre"] as? [String] == ["bat_a/toit", "bat_b"])

    // Vidé : la liste vide PART, c'est elle qui l'efface.
    saisie = SaisieObjet(toit)
    saisie.perimetre.codes = []
    _ = try await service.corriger(1, saisie.correction(de: toit), dans: residence)
    corps = try envoye(serveur, "PATCH /materiel/1")
    #expect(corps.keys.sorted() == ["rangement_perimetre"])
    #expect(corps["rangement_perimetre"] as? [String] == [])
}

@Test func retirerLeSeulBatimentRevientAuDefautCommeLeSite() throws {
    let arbre = ArbreDesPerimetres(try FixturesPerimetres.lus())
    let toit = try toit()
    var saisie = SaisieObjet(toit)
    saisie.perimetre.basculer("bat_a", arbre)
    // Le sélecteur retombe sur le périmètre par défaut, que le serveur tait : il part tel quel.
    #expect(saisie.correction(de: toit).rangementPerimetre == ["copropriete"])
}

@Test func uneFicheNeuveNEnvoieSonPerimetreQueSIlEstChoisi() async throws {
    let serveur = ServeurParMethode(["POST /materiel": (.created, servie(1))])
    let service = ServiceAPI(transport: { _ in serveur })
    var saisie = SaisieObjet(nature: .materiel, rangement: "Local jardin")
    saisie.libelle = "Brouette"
    _ = try await service.ajouter(saisie, dans: residence)
    #expect(try envoye(serveur, "POST /materiel")["rangement_perimetre"] == nil, "rien de choisi : rien ne part")
    saisie.perimetre.codes = ["jardin"]
    _ = try await service.ajouter(saisie, dans: residence)
    #expect(try envoye(serveur, "POST /materiel")["rangement_perimetre"] as? [String] == ["jardin"])
}

// MARK: - Le faux serveur, et la fiche suivante

@Test func leFauxServeurDitOuUneFicheSeRange() async throws {
    let service = ServiceSimule(delai: .zero)
    #expect(try await service.objets(residence, archives: false).first { $0.repere == "C-01" }?.ouSeRange
        == "Bât. A" + Separateur.tiret + "Boîte à clés du local vélos, crochet 1")
    // Un geste rend la fiche comme la liste la sert.
    #expect(try await service.agir(.vu(objet: 1), dans: residence).rangementLieu == "Bât. A")
    // Le périmètre par défaut se tait, comme une liste vide.
    let auDefaut = try await service.corriger(1, CorrectionObjet(rangementPerimetre: ["copropriete"]), dans: residence)
    #expect(auDefaut.rangementLieu.isEmpty)
    #expect(auDefaut.rangementPerimetre == ["copropriete"])
}

@MainActor
@Test func laFicheSuivanteReprendLePerimetreDeLaPrecedente() async throws {
    let etat = EtatMateriel()
    let porte = PorteMateriel(service: ServiceSimule(delai: .zero), installation: residence, avis: AvisDuGeste())
    await etat.charger(porte)
    var saisie = SaisieObjet(nature: .materiel, rangement: "Local jardin")
    saisie.libelle = "Brouette"
    saisie.perimetre.codes = ["jardin"]
    try await etat.ajouter(saisie, par: porte)
    #expect(etat.ficheNeuve.perimetre.codes == ["jardin"])
    #expect(etat.ficheNeuve.rangement == "Local jardin")
    #expect(etat.objets?.last?.rangementPerimetre == ["jardin"])
}

// MARK: - Ce qui s'annonce

/// L'annonce d'un retour dit où l'objet se range EN ENTIER, comme la carte et la fiche
/// (`ouSeRange(maj)` de `materiel-gestes.ts`) : le lieu exact seul taisait le bâtiment.
@MainActor
@Test func lAnnonceDuRetourDitOuIlSeRangeEnEntier() async throws {
    let exact = "Boîte à clés du local vélos, crochet 1"
    let avis = AvisDuGeste()
    let porte = PorteMateriel(service: ServiceSimule(delai: .zero), installation: residence, avis: avis)
    let etat = EtatMateriel()
    await etat.charger(porte)
    let cle = try #require(etat.objets?.first { $0.repere == "C-01" })
    #expect(await etat.agir(.prendre(objet: cle.id, de: nil), par: porte))
    let mienne = try #require(etat.objets?.first { $0.id == cle.id }?.mien)
    #expect(await etat.agir(.rendre(sortie: mienne.id), par: porte))
    #expect(avis.texte == TextesMateriel.annonceRendu("C-01", "Bât. A" + Separateur.tiret + exact))
}
