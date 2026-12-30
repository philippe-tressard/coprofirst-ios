// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// « Matériel & clés » (#910) : le parcours du ticket au faux serveur — ajouter, prendre, confier,
// rendre —, un seul geste à la fois, et l'écran en retard qui se relit.

@MainActor
private func porte(_ service: any ServiceMateriel) -> (PorteMateriel, AvisDuGeste) {
    let avis = AvisDuGeste()
    let installation = Installation(
        adresse: URL(string: "https://materiel.test")!, nom: "Résidence", aUnLogo: false, versionContrat: "4.47.0")
    return (PorteMateriel(service: service, installation: installation, avis: avis), avis)
}

@MainActor
@Test func unMembreDuConseilAjoutePrendConfieEtRend() async throws {
    let (porte, avis) = porte(ServiceSimule(delai: .zero))
    let etat = EtatMateriel()
    await etat.charger(porte)
    #expect(etat.objets?.map(\.repere) == ["C-01", "C-02", "M-01", "M-02"])
    #expect(etat.archives.map(\.repere) == ["C-09"])

    // Ajouter : un nom et un rangement ; le repère est le suivant de la série, la fiche s'ouvre.
    var saisie = SaisieObjet()
    saisie.libelle = "Cave commune"
    saisie.rangement = "Boîte à clés du local vélos, crochet 5"
    try await etat.ajouter(saisie, par: porte)
    let cle = try #require(etat.objets?.last)
    #expect(cle.repere == "C-04")
    #expect(etat.ouverte == cle.id)
    #expect(etat.aMontrer == cle.id, "l'écran l'amène sous les yeux")
    #expect(etat.ficheNeuve.rangement == saisie.rangement, "la fiche suivante reprend le rangement")
    #expect(cle.gesteDuMoment == .prendre)

    // Prendre : un appui ; le jour annoncé est celui que le serveur a posé.
    #expect(await etat.agir(.prendre(objet: cle.id, de: nil), par: porte))
    var lue = try #require(etat.objets?.first { $0.id == cle.id })
    let mienne = try #require(lue.mien)
    #expect(lue.etat == EtatObjet.sorti.rawValue)
    #expect(avis.texte == TextesMateriel.annonceRetour("C-04", FormatsDuSite.date(mienne.retourPrevu)))
    #expect(lue.gesteDuMoment == .rendre(mienne))

    // Confier : de main en main, à une personne sans compte, en garde permanente.
    var remise = SaisieRemise()
    remise.genre = .exterieur
    remise.personne.fonction = "Gardien"
    remise.personne.nom = "Marc Témoin"
    remise.retour.permanent = true
    let phrase = try await etat.soumettre(
        .confier(objet: cle.id, try #require(remise.remise(de: mienne))), par: porte)
    #expect(phrase == TextesMateriel.annonceConfie("C-04"))
    lue = try #require(etat.objets?.first { $0.id == cle.id })
    #expect(lue.sorties.map(\.nomEtFonction) == ["Marc Témoin (Gardien)"])
    #expect(lue.sorties.first?.retourPrevu == nil)
    #expect(lue.mien == nil)

    // Rendre : elle revient à sa place, et l'historique s'en souvient.
    let sortie = try #require(lue.sorties.first)
    #expect(await etat.agir(.rendre(sortie: sortie.id), par: porte))
    lue = try #require(etat.objets?.first { $0.id == cle.id })
    #expect(lue.etat == EtatObjet.disponible.rawValue)
    #expect(lue.sorties.isEmpty)
    #expect(avis.texte == TextesMateriel.annonceRendu("C-04", lue.rangement))
    let historique = try await porte.service.historique(de: cle.id, dans: porte.installation)
    #expect(historique.map(\.nom) == ["Marc Témoin", "Camille EXEMPLE"])
}

/// Un service dont les gestes attendent qu'on les lâche, ou refusent comme un écran en retard.
private final class ServiceLent: ServiceMateriel, @unchecked Sendable {
    let simule = ServiceSimule(delai: .zero)
    private let verrou = NSLock()
    private var lectures = 0
    private var attente: CheckedContinuation<Void, Never>?
    /// Lâché AVANT que le geste ne se soit garé : il ne se gare pas (sinon personne ne le reprendrait).
    private var lache = false
    var refus: String?
    /// Les lectures tombent (le réseau, après un geste qui a abouti).
    var lecturesCoupees = false

    var lecturesFaites: Int { verrou.withLock { lectures } }
    func lacher() {
        let garee = verrou.withLock {
            lache = true
            return attente
        }
        garee?.resume()
    }
    private func attendre() async {
        await withCheckedContinuation { suite in
            let dejaLache = verrou.withLock {
                if !lache { attente = suite }
                return lache
            }
            if dejaLache { suite.resume() }
        }
    }

    func objets(_ installation: Installation, archives: Bool) async throws -> [ObjetCommun] {
        if !archives { verrou.withLock { lectures += 1 } }
        if lecturesCoupees { throw ErreurService.horsLigne }
        return try await simule.objets(installation, archives: archives)
    }
    func agir(_ geste: GesteObjet, dans installation: Installation) async throws -> ObjetCommun {
        if let refus { throw ErreurService.refus(.init(phrase: refus)) }
        if case .vu = geste { await attendre() }
        return try await simule.agir(geste, dans: installation)
    }
    func historique(de objet: Int, dans installation: Installation) async throws -> [Detention] { [] }
    func ajouter(_ saisie: SaisieObjet, dans installation: Installation) async throws -> ObjetCommun {
        try await simule.ajouter(saisie, dans: installation)
    }
    func corriger(_ objet: Int, _ correction: CorrectionObjet, dans installation: Installation) async throws
        -> ObjetCommun {
        try await simule.corriger(objet, correction, dans: installation)
    }
    func archiver(_ objet: Int, _ archivee: Bool, dans installation: Installation) async throws {
        try await simule.archiver(objet, archivee, dans: installation)
    }
    func supprimer(_ objet: Int, dans installation: Installation) async throws {
        try await simule.supprimer(objet, dans: installation)
    }
    func etiquettes(_ choix: ChoixEtiquettes, dans installation: Installation) async throws -> URL {
        try await simule.etiquettes(choix, dans: installation)
    }
}

@MainActor
@Test func unSeulGesteALaFois() async throws {
    let service = ServiceLent()
    let (porte, _) = porte(service)
    let etat = EtatMateriel()
    await etat.charger(porte)
    // « Vu » part et tarde : tant qu'il vole, un autre appui ne part pas.
    let premier = Task { await etat.agir(.vu(objet: 1), par: porte) }
    while !etat.occupe { await Task.yield() }
    #expect(etat.enVol == 1)
    #expect(await etat.agir(.prendre(objet: 1, de: nil), par: porte) == false)
    #expect(etat.objets?.first?.sorties.isEmpty == true, "le second appui n'a rien envoyé")
    service.lacher()
    #expect(await premier.value)
    #expect(!etat.occupe)
    #expect(etat.objets?.first?.aVerifier == false)
}

@MainActor
@Test func unEcranEnRetardDitLaPhraseEtSeRelit() async throws {
    let service = ServiceLent()
    let (porte, avis) = porte(service)
    let etat = EtatMateriel()
    await etat.charger(porte)
    #expect(service.lecturesFaites == 1)
    // Quelqu'un d'autre l'a rendu entre-temps : le serveur répond 409, avec sa phrase.
    service.refus = "Cet exemplaire est déjà rendu : rafraîchissez la page."
    #expect(await etat.agir(.rendre(sortie: 22), par: porte) == false)
    #expect(avis.texte == service.refus)
    #expect(avis.ton == .error)
    #expect(service.lecturesFaites == 2, "la liste affichée n'était plus vraie : elle se relit")
    // Le geste d'une feuille : le refus lui revient (il se lit en tête de feuille), la liste relue aussi.
    await #expect(throws: ErreurService.self) {
        try await etat.soumettre(.retour(sortie: 22, .permanent), par: porte)
    }
    #expect(service.lecturesFaites == 3)
}

@MainActor
@Test func archiverPuisSupprimerPasseParLesArchives() async throws {
    let (porte, avis) = porte(ServiceSimule(delai: .zero))
    let etat = EtatMateriel()
    await etat.charger(porte)
    let tondeuse = try #require(etat.objets?.first { $0.repere == "M-01" })
    await etat.archiver(tondeuse, true, par: porte)
    #expect(etat.objets?.contains { $0.repere == "M-01" } == false)
    let rangee = try #require(etat.archives.first { $0.repere == "M-01" })
    #expect(avis.texte == TextesMateriel.auxArchives("M-01"))
    await etat.supprimer(rangee, par: porte)
    #expect(!etat.archives.contains { $0.repere == "M-01" })
    #expect(avis.texte == TextesMateriel.ficheSupprimee)
    // Une fiche encore en main ne s'archive pas : le serveur le refuse, la liste reste.
    let echelle = try #require(etat.objets?.first { $0.repere == "M-02" })
    await etat.archiver(echelle, true, par: porte)
    #expect(avis.ton == .error)
    #expect(etat.objets?.contains { $0.repere == "M-02" } == true)
}

@Test func lesDestinatairesSontLesComptesActifsEtLeCarnet() async throws {
    let listes = try await ServiceSimule(delai: .zero).detenteursPossibles(
        Installation(adresse: URL(string: "https://materiel.test")!, nom: "Résidence", aUnLogo: false))
    let comptes = try FixturesUtilisateursAdmin.lus()
    #expect(listes.comptes.count == comptes.filter(\.actif).count)
    let actifs = comptes.filter(\.actif).sorted(by: EtatUtilisateursAdmin.parNom)
    #expect(listes.comptes.map(\.nom) == actifs.map(\.nomAffiche))
    #expect(!listes.prestataires.isEmpty)
}

/// Le serveur a archivé, puis la relecture tombe : la fiche a quand même changé de liste — l'avis
/// le dit, et ses gestes de fiche active seraient refusés.
@MainActor
@Test func uneFicheArchiveeChangeDeListeMemeSiLaRelectureTombe() async throws {
    let service = ServiceLent()
    let (porte, _) = porte(service)
    let etat = EtatMateriel()
    await etat.charger(porte)
    let fiche = try #require(etat.objets?.first { $0.sorties.isEmpty })
    service.lecturesCoupees = true
    await etat.archiver(fiche, true, par: porte)
    #expect(etat.objets?.contains { $0.id == fiche.id } == false)
    #expect(etat.archives.first { $0.id == fiche.id }?.archivee == true)
    await etat.archiver(try #require(etat.archives.first { $0.id == fiche.id }), false, par: porte)
    #expect(etat.objets?.first { $0.id == fiche.id }?.archivee == false)
    #expect(!etat.archives.contains { $0.id == fiche.id })
}
