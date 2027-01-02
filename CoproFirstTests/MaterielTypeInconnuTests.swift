// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Espace CS › « Matériel & clés », une fiche d'un type que l'app ne connaît pas (#927),
// inventé ici : un serveur plus récent en ajoutera un jour, comme il a ajouté les consommables
// (coprofirst#4415, que l'app connaît depuis). L'écran le lit sans tomber (énumérations ouvertes) ; il ne
// doit ni le prêter comme une clé, ni fermer sa correction.

/// Une fiche telle que le serveur la servirait : un type et un état que l'app ne nomme pas,
/// une quantité hors des bornes d'une clé.
private func inconnue(quantite: Int, etat: String = "disponible", sorties: String = "[]") throws -> ObjetCommun {
    ObjetCommun(
        try Relecture.generee(
            Components.Schemas.ObjetRead.self, json: inconnueServie(quantite: quantite, etat: etat, sorties: sorties)))
}

private func inconnueServie(quantite: Int, etat: String = "disponible", sorties: String = "[]") -> String {
    """
        {"id": 7, "nature": "badge_visiteur", "repere": "V-01", "libelle": "Badges visiteurs", "quantite": \(quantite),
         "perdus": 0, "disponibles": \(quantite), "etat": "\(etat)", "a_verifier": false, "perimetre_cible": [],
         "ouvre_libelle": "", "en_panne": false, "archivee": false, "rangement": "Armoire du conseil",
         "rangement_lieu": "",
         "photos_urls": [], "cree_le": "2026-12-30T08:30:00Z", "sorties": \(sorties)}
        """
}

private func cle() throws -> ObjetCommun {
    try #require(try FixturesMateriel.lus().objets.first { $0.repere == "C-01" })
}

@Test func unTypeInconnuSeLitAvecSonCode() throws {
    let visiteurs = try inconnue(quantite: 150, etat: "en_revision")
    #expect(visiteurs.nature == "badge_visiteur")
    #expect(visiteurs.etat == "en_revision")
    #expect(visiteurs.quantite == 150)
    #expect(!visiteurs.sePrete)
    #expect(try cle().sePrete)
}

@Test func unTypeInconnuNeSePretePas() throws {
    var visiteurs = try inconnue(quantite: 40)
    // Repliée : pas de « Je prends ». Dépliée : ni prêt, ni « Introuvable », ni « En panne » ;
    // « Vu » reste.
    #expect(visiteurs.gesteDuMoment == nil)
    #expect(visiteurs.gestesDeLaPlace == [.vu])
    // Lever ce qu'un autre écran a posé reste permis : le serveur juge.
    visiteurs.enPanne = true
    visiteurs.perdus = 1
    #expect(visiteurs.gestesDeLaPlace == [.vu, .retrouve, .repare])
    // La tournée, elle, vaut pour tout ce qui se range.
    visiteurs.aVerifier = true
    #expect(visiteurs.vuDuMoment)
    // Une clé garde ses gestes.
    #expect(try cle().gesteDuMoment == .prendre)
    #expect(try cle().gestesDeLaPlace == [.prendre, .confier, .vu, .introuvable])
}

/// Un exemplaire d'un type inconnu servi « sorti » (d'un type à venir, on ne sait pas) : seul ce qui LÈVE la sortie reste — « Rendu », le serveur juge,
/// comme « Retrouvé » et « Réparé ». Ni « Je le prends », ni « Confier à… », ni « Autre date », ni
/// « Perdu » (relecture de la PR 938).
@Test func unExemplaireSortiDUnTypeInconnuNeSeRePretePas() throws {
    func sortie(moi: Bool) -> String {
        """
        [{"id": 71, "genre": "compte", "nom": "Camille EXEMPLE", "moi": \(moi), "pris_le": "2026-12-28T17:20:00Z",
          "retour_prevu": "2027-01-04", "en_retard": false, "perdu": false, "saisi_par_nom": "Camille EXEMPLE"}]
        """
    }
    for moi in [true, false] {
        let visiteurs = try inconnue(quantite: 40, sorties: sortie(moi: moi))
        let sortie = try #require(visiteurs.sorties.first)
        #expect(visiteurs.gestes(de: sortie) == [.rendre])
        #expect(visiteurs.gesteDuMoment == (moi ? .rendre(sortie) : nil))
    }
    // Une clé garde les siens : des mains d'un autre, puis des miennes.
    let cle = try #require(try FixturesMateriel.lus().objets.first { $0.repere == "C-02" })
    #expect(cle.sorties.map { cle.gestes(de: $0) } == [
        [.rendre, .prendre, .confier, .autreDate, .perdu], [.rendre, .confier, .autreDate, .perdu],
    ])
}

@Test(arguments: [0, 150, 500])
func laFicheDUnTypeInconnuSeCorrigeSansToucherSaQuantite(quantite: Int) async throws {
    let visiteurs = try inconnue(quantite: quantite)
    var saisie = SaisieObjet(visiteurs)
    #expect(!saisie.typeConnu)
    // Ses bornes sont celles du serveur : la feuille ne les juge pas, « Enregistrer » reste offert.
    #expect(!saisie.incomplete(correction: true))
    saisie.libelle = "Badges visiteurs, bleus"
    let correction = saisie.correction(de: visiteurs)
    #expect(correction.libelle == "Badges visiteurs, bleus")
    // Ce qui PART le dit : le nom seul — une feuille qui ne règle pas la quantité ne la réécrit pas.
    let serveur = ServeurParMethode(["PATCH /materiel/7": (.ok, inconnueServie(quantite: quantite))])
    let residence = Installation(
        adresse: URL(string: "https://materiel.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)
    _ = try await ServiceAPI(transport: { _ in serveur }).corriger(7, correction, dans: residence)
    let corps = try #require(serveur.corps(de: "PATCH /materiel/7"))
    let envoye = try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
    #expect(envoye.keys.sorted() == ["libelle"])
    // Les autres bornes du contrat, elles, tiennent toujours.
    saisie.libelle = String(repeating: "a", count: LimitesMateriel.libelleMax + 1)
    #expect(saisie.incomplete(correction: true))
}

@Test func uneCleGardeSesBornesEtSonIndication() throws {
    var saisie = SaisieObjet(try cle())
    #expect(saisie.typeConnu)
    #expect(!saisie.incomplete(correction: true))
    for horsBornes in [0, NatureObjet.cle.quantites.upperBound + 1] {
        saisie.quantite = horsBornes
        #expect(saisie.incomplete(correction: true), "\(horsBornes)")
    }
    // La feuille ne présente pas un type inconnu comme une clé : aucune indication de nom.
    #expect(!TextesSaisieMateriel.nomIndication(saisie.natureConnue).isEmpty)
    #expect(TextesSaisieMateriel.nomIndication(SaisieObjet(try inconnue(quantite: 3)).natureConnue).isEmpty)
}
