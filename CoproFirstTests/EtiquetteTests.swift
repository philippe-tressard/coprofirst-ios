// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Le QR code d'une étiquette ouvre sa fiche dans l'app (#926) : l'adresse, le compte qui se lit
// d'abord, celui qui n'a pas l'Espace CS, et la fiche absente ou archivée.

private let tilleuls = ServiceSimule.residence
private let materiel = OngletVise(page: "espace-cs", onglet: "materiel")

private func lien(_ chemin: String) throws -> Destination {
    let url = try #require(URL(string: "https://tilleuls.example.com" + chemin))
    return try #require(LienUniversel.destination(url))
}

@Test(arguments: [
    ("/espace-cs/materiel#objet-3", 3), ("/espace-cs/materiel/#objet-3", 3),
    ("/espace-cs/materiel", nil), ("/espace-cs/materiel#objet-abc", nil), ("/espace-cs/materiel#msg-3", nil),
] as [(String, Int?)])
func lEtiquetteDesigneSaFiche(chemin: String, fiche: Int?) throws {
    #expect(try lien(chemin).ecran == .page("espace-cs", onglet: "materiel", fiche: fiche))
}

/// Les autres onglets restent au site : lui seul les a dans un QR code.
@Test(arguments: ["/espace-cs/baux", "/espace-cs/materiel/3", "/espace-cs/badges#acces-3"])
func lesAutresAdressesDeLEspaceCSRestentAuSite(chemin: String) throws {
    let url = try #require(URL(string: "https://tilleuls.example.com" + chemin))
    #expect(try lien(chemin).ecran == .navigateur(url))
}

/// Le rappel d'un retard porte la même adresse : touché dans la cloche, il ouvre la fiche.
@Test func leRappelDUnRetardOuvreLaFiche() {
    let destination = Destination.duLien("/espace-cs/materiel#objet-2", dans: tilleuls)
    #expect(destination?.ecran == .page("espace-cs", onglet: "materiel", fiche: 2))
}

// MARK: - Le compte d'abord

/// Une résidence connue, dont l'app garde (`gardes`) ou non les droits du compte ; le serveur en sert `servis`.
@MainActor
private func parcours(gardes: [String]?, servis: [String]) throws -> Parcours {
    let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
    let service = ServiceSimule(delai: .zero)
    service.delaiProfil = .milliseconds(20)
    service.profilSimule.accesMenu = servis
    let parcours = Parcours(
        service: service,
        connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    parcours.connues.retenir(tilleuls)
    if let gardes {
        var profil = service.profilSimule
        profil.accesMenu = gardes
        parcours.connues.noter(profil, pour: tilleuls)
    }
    return parcours
}

private let conseil = ["tous", "resident", "cs"]
private let resident = ["tous", "resident"]

/// App fermée, session gardée : le compte n'est pas encore lu quand la résidence s'ouvre. Gardés d'avant une
/// élection, ses droits ne valent pas mieux qu'absents.
@MainActor @Test(arguments: [nil, resident] as [[String]?])
func leLienAttendQueLeCompteSoitLu(gardes: [String]?) async throws {
    let parcours = try parcours(gardes: gardes, servis: conseil)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    parcours.ouvrir(tilleuls)
    #expect(parcours.porte.ongletVise == nil && parcours.porte.attendLeCompte != nil, "pas encore refusé")
    #expect(parcours.avisDesPortes.texte == nil)
    await parcours.rafraichirProfil()
    #expect(parcours.ouverteDansPlus == "espace-cs")
    #expect(parcours.porte.ongletVise == materiel)
    #expect(parcours.porte.ficheVisee == 3)
    #expect(parcours.porte.attendLeCompte == nil)
    #expect(parcours.avisDesPortes.texte == nil)
}

/// Les droits gardés suffisent : rien n'attend.
@MainActor @Test func leLienDuConseilSOuvreAussitot() throws {
    let parcours = try parcours(gardes: conseil, servis: conseil)
    parcours.ouvrir(tilleuls)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    #expect(parcours.porte.ongletVise == materiel)
    #expect(parcours.porte.ficheVisee == 3)
}

/// Hors du conseil : le Fil, et l'app le dit, une fois le compte lu. Rien ne reste de la demande.
@MainActor @Test(arguments: [nil, resident] as [[String]?])
func unCompteHorsDuConseilRevientAuFilEtLApprend(gardes: [String]?) async throws {
    let parcours = try parcours(gardes: gardes, servis: resident)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    parcours.ouvrir(tilleuls)
    await parcours.rafraichirProfil()
    #expect(parcours.onglet == OrdrePages.idFil)
    #expect(parcours.porte.ongletVise == nil && parcours.porte.ficheVisee == nil)
    #expect(parcours.avisDesPortes.texte == ErreurService.introuvable.phrase)
}

/// Le compte ne se lit pas : la demande tombe, sans dire un refus que personne n'a prononcé.
@MainActor @Test func unCompteIllisibleNAttendPas() async throws {
    let parcours = try parcours(gardes: nil, servis: conseil)
    _ = await parcours.service.deconnecter(tilleuls)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    parcours.ouvrir(tilleuls)
    await parcours.rafraichirProfil()
    #expect(parcours.porte.attendLeCompte == nil)
    #expect(parcours.onglet == OrdrePages.idFil)
    #expect(parcours.avisDesPortes.texte == nil)
}

/// Une demande plus récente, ou la sortie de la résidence, remplace celle qui attendait.
@MainActor @Test func uneDemandeQuiAttendNeSurvitPas() async throws {
    let parcours = try parcours(gardes: resident, servis: conseil)
    parcours.ouvrir(tilleuls)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    parcours.suivre(try lien("/annuaire"))
    #expect(parcours.porte.attendLeCompte == nil)
    parcours.suivre(try lien("/espace-cs/materiel#objet-3"))
    #expect(parcours.porte.attendLeCompte != nil)
    parcours.changer(pour: nil)
    #expect(parcours.porte.attendLeCompte == nil)
}

// MARK: - La fiche dans la liste

@MainActor
private func porte(_ service: any ServiceMateriel = ServiceSimule(delai: .zero)) -> (PorteMateriel, AvisDuGeste) {
    let avis = AvisDuGeste()
    return (PorteMateriel(service: service, installation: tilleuls, avis: avis), avis)
}

/// Dépliée, son bandeau ouvert, hors de tout filtre — que la liste soit déjà lue ou non.
@MainActor @Test(arguments: [true, false])
func laFicheDeLEtiquetteSeDeplie(dejaLue: Bool) async {
    let (porte, avis) = porte()
    let etat = EtatMateriel()
    if dejaLue {
        await etat.charger(porte)
        etat.filtre.recherche = "rien de tel"
    }
    await etat.viser(3, par: porte)
    if !dejaLue { await etat.charger(porte) }
    #expect(etat.ouverte == 3 && etat.aMontrer == 3)
    #expect(etat.bandeauOuvert == .type(.materiel))
    #expect(etat.filtre == FiltreObjets())
    #expect(avis.texte == nil)
    #expect(etat.tenue == 3)
    // Demandée une fois : une relecture ne la rouvre pas.
    etat.ouverte = nil
    await etat.charger(porte)
    #expect(etat.ouverte == nil)
}

@MainActor @Test func uneFicheArchiveeOuAbsenteSeDit() async {
    let (porte, avis) = porte()
    let etat = EtatMateriel()
    await etat.charger(porte)
    await etat.viser(9, par: porte)
    #expect(avis.texte == TextesMateriel.auxArchives("C-09"))
    #expect(avis.ton == .info)
    await etat.viser(404, par: porte)
    #expect(avis.texte == TextesMateriel.ficheAbsente)
    #expect(etat.ouverte == nil && etat.tenue == nil, "une fiche absente ne se retient pas")
}

/// L'écran reconstruit avant la réponse de la liste (#926) : la fiche attendue se retient déjà.
@MainActor @Test func uneFicheAttendueSeTientAvantLaListe() async {
    let etat = EtatMateriel()
    await etat.viser(3, par: porte().0)
    #expect(etat.ouverte == nil && etat.tenue == 3)
}

/// Une étiquette collée depuis la dernière lecture : la liste se relit avant de dire que la fiche n'existe plus.
@MainActor @Test func uneFicheAjouteeAilleursSeRelitAvantDEtreDiteAbsente() async throws {
    let service = ServiceSimule(delai: .zero)
    let (porte, avis) = porte(service)
    let etat = EtatMateriel()
    await etat.charger(porte)
    var saisie = SaisieObjet()
    (saisie.libelle, saisie.rangement) = ("Cave commune", "Armoire du conseil")
    let ajoutee = try await service.ajouter(saisie, dans: tilleuls)
    await etat.viser(ajoutee.id, par: porte)
    #expect(etat.ouverte == ajoutee.id)
    #expect(avis.texte == nil)
}
