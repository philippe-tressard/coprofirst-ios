// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// La porte de navigation (#18, partagée avec les notifications #17) : un lien devient
// une destination, et une seule porte l'ouvre.

private let tilleuls = ServiceSimule.residence
private let affaires = "mes-demandes"

private func lien(_ texte: String) throws -> Destination {
    let url = try #require(URL(string: texte))
    return try #require(LienUniversel.destination(url))
}

// MARK: - Les chemins de l'AASA servi par les installations (coprofirst#2459)

@Test func chaqueCheminDeLAASAMeneASonEcran() throws {
    #expect(try lien("https://tilleuls.example.com/").ecran == .accueil)
    #expect(try lien("https://tilleuls.example.com").ecran == .accueil, "le QR de la fiche d'arrivée")
    #expect(try lien("https://tilleuls.example.com/tickets").ecran == .page(affaires))
    #expect(try lien("https://tilleuls.example.com/tickets/23").ecran == .affaire(id: 23, message: nil))
    #expect(try lien("https://tilleuls.example.com/tickets/23#msg-45").ecran == .affaire(id: 23, message: 45))
    #expect(try lien("https://tilleuls.example.com/auth/connexion").ecran == .connexion)
}

@Test func lesActualitesSontLaVueAffaires() throws {
    #expect(try lien("https://tilleuls.example.com/actualites").ecran == .page(affaires))
    #expect(try lien("https://tilleuls.example.com/actualites#pub-7").ecran == .page(affaires))
}

@Test func unLienAJetonSOuvreDansSafariIntegreAvecSonJeton() throws {
    for texte in [
        "https://tilleuls.example.com/auth/verifier-email?token=abc",
        "https://tilleuls.example.com/auth/reinitialisation-mdp?token=abc",
    ] {
        let url = try #require(URL(string: texte))
        #expect(try lien(texte).ecran == .navigateur(url), "le jeton n'est pas perdu")
    }
}

@Test func unCheminInconnuOuMalFormeResteAuSite() throws {
    let inconnu = try #require(URL(string: "https://tilleuls.example.com/mentions-legales"))
    #expect(try lien(inconnu.absoluteString).ecran == .navigateur(inconnu))
    let illisible = try #require(URL(string: "https://tilleuls.example.com/tickets/abc"))
    #expect(try lien(illisible.absoluteString).ecran == .navigateur(illisible))
}

@Test func uneRouteDuMenuOuvreSaPage() throws {
    #expect(try lien("https://tilleuls.example.com/annuaire").ecran == .page("annuaire"))
}

@Test func lAdresseEstCelleDUneInstallation() throws {
    #expect(try lien("https://TILLEULS.example.com/tickets/1").adresse == tilleuls.adresse, "hôte normalisé")
    let avecPort = try lien("https://essai.example.com:8443/")
    #expect(avecPort.adresse.absoluteString == "https://essai.example.com:8443")
    #expect(AdresseInstallation.enSaisie(avecPort.adresse) == "essai.example.com:8443")
}

@Test func seulHTTPSPasse() throws {
    for texte in ["http://tilleuls.example.com/tickets/1", "coprofirst://tilleuls.example.com/", "https:///tickets/1"] {
        let url = try #require(URL(string: texte))
        #expect(LienUniversel.destination(url) == nil, "\(texte)")
    }
}

// MARK: - L'aiguillage dans la résidence ouverte

@Test func unePageSePoseDansLaBarrePlusOuSurLeFil() {
    let pages = ["tableau-de-bord", "residence", affaires, "mon-lot", "annuaire", "faq"]
    #expect(Aiguillage.aiguiller(.page("residence"), pages: pages, visibles: 4) == .onglet("residence"))
    #expect(Aiguillage.aiguiller(.page("faq"), pages: pages, visibles: 4) == .onglet(Aiguillage.idPlus))
    #expect(
        Aiguillage.aiguiller(.page("admin"), pages: pages, visibles: 4) == .onglet(OrdrePages.idFil),
        "une page réservée que le compte ne voit pas")
    // Le Profil n'est pas une page du menu : dans « Plus », ou en bas de la barre latérale (#809).
    #expect(Aiguillage.aiguiller(.page("profil"), pages: pages, visibles: 4) == .onglet(Aiguillage.idPlus))
    #expect(Aiguillage.aiguiller(.page("profil"), pages: pages, visibles: .max) == .onglet("profil"))
    #expect(Aiguillage.aiguiller(.connexion, pages: pages, visibles: 4) == .onglet(OrdrePages.idFil))
}

@Test func uneAffaireSOuvreDansSonOngletSinonEnFeuille() {
    let affaire = Destination.Ecran.affaire(id: 41, message: nil)
    #expect(
        Aiguillage.aiguiller(affaire, pages: ["tableau-de-bord", affaires], visibles: 4)
            == .affaireDansLOnglet(onglet: affaires, id: 41))
    let auDela = ["tableau-de-bord", "residence", "mon-lot", "annuaire", affaires]
    #expect(Aiguillage.aiguiller(affaire, pages: auDela, visibles: 4) == .affaireEnFeuille(id: 41))
    #expect(Aiguillage.aiguiller(affaire, pages: ["tableau-de-bord"], visibles: 4) == .affaireEnFeuille(id: 41))
}

/// L'onglet du cadre : celui qu'on demande, le premier pour un onglet que le compte n'a pas (#750).
@MainActor @Test func unOngletQueLeCompteNAPasLaisseLePremier() {
    let barre = ["validations", "baux"].map {
        OngletDuSite(id: $0, libelle: $0, reserve: nil, ouvertOperateur: false)
    }
    #expect(CadreAOnglets.actif("baux", dans: barre)?.id == "baux")
    #expect(CadreAOnglets.actif("inconnu", dans: barre)?.id == "validations")
    #expect(CadreAOnglets.actif(nil, dans: barre)?.id == "validations")
    #expect(CadreAOnglets.actif("baux", dans: []) == nil)
}

// MARK: - La porte : résidence ouverte, connue, ou jamais vue

@MainActor
private func parcoursDeTest(ouverte: Installation? = nil, connues: [Installation] = []) throws -> Parcours {
    let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
    let parcours = Parcours(
        service: ServiceSimule(delai: .milliseconds(1)),
        connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
    connues.forEach(parcours.connues.retenir)
    if let ouverte { parcours.ouvrir(ouverte) }
    return parcours
}

@MainActor @Test func dansLaResidenceOuverteLEcranSOuvreAussitot() throws {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    parcours.suivre(try lien("https://tilleuls.example.com/tickets/41"))
    #expect(parcours.ouverte == tilleuls)
    #expect(parcours.onglet == affaires)
    #expect(parcours.porte.affaireDansLOnglet == 41)
    #expect(parcours.porte.enAttente == nil)
}

@MainActor @Test func uneAffaireHorsDeLaBarreSOuvreEnFeuille() throws {
    var residence = tilleuls
    residence.ordrePages = ["tableau-de-bord", "residence", "mon-lot", "annuaire", affaires]
    let parcours = try parcoursDeTest(ouverte: residence)
    parcours.suivre(try lien("https://tilleuls.example.com/tickets/41"))
    #expect(parcours.porte.affaireEnFeuille?.id == 41)
    #expect(parcours.onglet == OrdrePages.idFil, "l'onglet ne change pas sous la feuille")
}

@MainActor @Test func uneResidenceConnueSeRouvreParSaConnexionPuisMontreLEcran() throws {
    let autre = ServiceSimule.demo
    let parcours = try parcoursDeTest(ouverte: autre, connues: [tilleuls])
    let destination = try lien("https://tilleuls.example.com/tickets/41")
    parcours.suivre(destination)
    #expect(parcours.ouverte == nil, "le lien vise une autre résidence")
    #expect(parcours.reconnue == tilleuls)
    #expect(parcours.chemin == [.connexion(.init(installation: tilleuls))])
    #expect(parcours.porte.enAttente == destination)
    parcours.ouvrir(tilleuls)  // Face ID ou mot de passe
    #expect(parcours.onglet == affaires)
    #expect(parcours.porte.affaireDansLOnglet == 41)
    #expect(parcours.porte.enAttente == nil)
}

@MainActor @Test func sansDecouverteUnHoteJamaisVuNOuvreRien() throws {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    let ailleurs = try lien("https://inconnue.example.org/")
    #expect(parcours.suivre(ailleurs, decouvrir: false) == false, "une notification ne découvre pas (#17)")
    #expect(parcours.ouverte == tilleuls)
    #expect(parcours.chemin.isEmpty && parcours.porte.enAttente == nil)
}

@MainActor @Test func laDerniereResidenceGardeSonEcranDEntree() throws {
    let parcours = try parcoursDeTest(connues: [tilleuls])
    #expect(parcours.connues.derniere == tilleuls)
    parcours.suivre(try lien("https://tilleuls.example.com/tickets/41"))
    #expect(parcours.chemin.isEmpty, "le retour par Face ID de l'entrée reste à l'écran")
    #expect(parcours.ouvertureLibre(tilleuls))
    parcours.ouvrir(tilleuls)
    #expect(parcours.porte.affaireDansLOnglet == 41)
}

@MainActor @Test func unHoteJamaisVuPasseParLaConnexionPreRemplieVenueDUnLien() throws {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    let destination = try lien("https://inconnue.example.org/tickets/3")
    parcours.suivre(destination)
    #expect(parcours.ouverte == nil)
    #expect(parcours.reconnue == nil, "aucune palette ni nom avant la découverte")
    #expect(
        parcours.chemin == [.connexion(.init(adresse: destination.adresse, origine: .lien))],
        "l'hôte se confirme comme après un scan (#82)")
    #expect(parcours.connues.liste.contains { $0.adresse == destination.adresse } == false, "rien n'est retenu")
}

@MainActor @Test func unLienEnAttenteNeSuitPasUneAutreResidence() throws {
    let parcours = try parcoursDeTest(connues: [tilleuls])
    parcours.suivre(try lien("https://tilleuls.example.com/tickets/41"))
    parcours.ouvrir(ServiceSimule.demo)
    #expect(parcours.onglet == OrdrePages.idFil)
    #expect(parcours.porte.affaireDansLOnglet == nil)
    #expect(parcours.porte.enAttente == nil, "abandonné, il ne ressort pas plus tard")
}

@MainActor @Test func auLancementLeRetourNOuvrePasUneAutreResidenceQueCelleDuLien() throws {
    let parcours = try parcoursDeTest(connues: [tilleuls, ServiceSimule.demo])  // la dernière : la démo
    parcours.suivre(try lien("https://tilleuls.example.com/tickets/41"))
    #expect(parcours.ouvertureLibre(ServiceSimule.demo) == false, "le Face ID d'office de la dernière résidence attend")
    #expect(parcours.ouvertureLibre(tilleuls))
    parcours.chemin = []  // l'utilisateur revient de la connexion du lien
    #expect(parcours.porte.enAttente == nil)
    #expect(parcours.ouvertureLibre(ServiceSimule.demo))
}

@MainActor @Test func unElementDuFilSOuvreDepuisLeFil() throws {
    let sondage = Aiguillage.aiguiller(.element("sondage_ouvert:7"), pages: [affaires], visibles: 4)
    #expect(sondage == .elementDuFil("sondage_ouvert:7"))
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    parcours.onglet = affaires
    parcours.suivre(Destination(adresse: tilleuls.adresse, ecran: .element("ticket_ouvert:41")))
    #expect(parcours.onglet == OrdrePages.idFil)
    #expect(parcours.aOuvrir == "ticket_ouvert:41")
}

@MainActor @Test func unLienDeConnexionVersLaResidenceOuverteMeneAuFil() throws {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    parcours.onglet = affaires
    parcours.suivre(try lien("https://tilleuls.example.com/auth/connexion"))
    #expect(parcours.ouverte == tilleuls)
    #expect(parcours.onglet == OrdrePages.idFil)
}

/// Le compte ouvert, membre des publics `acces` du menu (`acces_menu` servi).
@MainActor
private func parcoursAuMenu(_ acces: [String], visibles: PresentationNavigation = .barreDuBas) throws -> Parcours {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    var profil = ServiceSimule().profilSimule
    profil.accesMenu = acces
    parcours.connues.noter(profil, pour: tilleuls)
    parcours.presenter(visibles)
    return parcours
}

private let baux = OngletVise(page: "espace-cs", onglet: "baux")

/// D'un écran à l'onglet d'une autre page (#750) : dans « Plus » comme dans la barre latérale.
@MainActor @Test(arguments: [PresentationNavigation.barreDuBas, .barreLaterale])
func unOngletViseSuitSaPage(_ presentation: PresentationNavigation) throws {
    let parcours = try parcoursAuMenu(["tous", "resident", "cs"], visibles: presentation)
    parcours.suivre(baux, auSite: TablesEspaceCS.routes["baux"], dans: tilleuls)
    #expect(parcours.porte.ongletVise == baux)
    #expect(parcours.porte.pageWeb == nil)
    if presentation == .barreLaterale {
        #expect(parcours.onglet == "espace-cs")
    } else {
        #expect(parcours.onglet == Aiguillage.idPlus && parcours.ouverteDansPlus == "espace-cs")
    }
    // Un autre écran demandé avant que le cadre l'ait prise : la demande tombe.
    parcours.suivre(Destination(adresse: tilleuls.adresse, ecran: .page("espace-cs")))
    #expect(parcours.porte.ongletVise == nil)
}

/// Le sous-onglet voyage avec son onglet, et tombe avec lui (#872) : la page demandée s'ouvre sans la
/// fiche laissée la dernière fois.
@MainActor @Test func lesArchivesDemandeesSuiventLeurOnglet() throws {
    let parcours = try parcoursAuMenu(["tous", "resident", "cs"])
    let laissee = SelectionsDeLaPage(memoire: parcours.selections, page: "espace-cs")
    laissee.noter(onglet: OngletVise(page: "espace-cs", onglet: "reporting"))
    let archives = Destination.Ecran.page("espace-cs", onglet: "baux", sous: ListeDesBaux.archives)
    parcours.suivre(Destination(adresse: tilleuls.adresse, ecran: archives))
    #expect(parcours.porte.ongletVise == OngletVise(page: "espace-cs", onglet: "baux", sous: "archives"))
    #expect(laissee.onglet == nil)
    for (page, onglet) in [("mon-lot", "location"), ("espace-cs", "baux")] {
        let table = OngletsDuSite.parPage[page]?.first { $0.id == onglet }
        #expect(table?.sous.contains(ListeDesBaux.archives) == true, "le mot du site : \(page)/\(onglet)")
    }
}

@Test func unAutreOngletSOuvreSurSonPremierSousOnglet() {
    var ouvert = OngletVise(page: "mon-lot", onglet: "location", sous: "archives")
    ouvert.choisi = "location"
    #expect(ouvert.sous == "archives", "le même onglet touché ne change rien")
    ouvert.choisi = "lots"
    #expect(ouvert == OngletVise(page: "mon-lot", onglet: "lots"))
}

/// Un ancien lien `/mon-lot/location` n'est pas une page de l'app : le site le reçoit, et mène le
/// conseil à Espace CS › Baux (#793, coprofirst#4032).
@Test func unAncienLienVersLaGestionLocativeVaAuSite() throws {
    let adresse = try #require(URL(string: "https://tilleuls.example.com/mon-lot/location"))
    #expect(LienUniversel.destination(adresse)?.ecran == .navigateur(adresse))
}

/// L'administrateur seul n'a pas l'Espace CS à son menu : la page du site, qui la lui sert — la
/// porte le menait au Fil (#750).
@MainActor @Test func unePageHorsDuMenuSOuvreSurLeSite() throws {
    let parcours = try parcoursAuMenu(["tous", "resident", "admin"])
    parcours.onglet = "mon-lot"
    parcours.suivre(baux, auSite: TablesEspaceCS.routes["baux"], dans: tilleuls)
    #expect(parcours.porte.pageWeb?.url.absoluteString == "https://tilleuls.example.com/espace-cs/baux")
    #expect(parcours.onglet == "mon-lot", "l'écran reste derrière")
    #expect(parcours.porte.ongletVise == nil)
}

@MainActor @Test func unLienAJetonNeQuittePasLaResidence() throws {
    let parcours = try parcoursDeTest(ouverte: tilleuls)
    let url = try #require(URL(string: "https://inconnue.example.org/auth/verifier-email?token=abc"))
    parcours.suivre(try #require(LienUniversel.destination(url)))
    #expect(parcours.porte.pageWeb?.url == url)
    #expect(parcours.ouverte == tilleuls)
}

/// Demander l'accès et retrouver son mot de passe : le site, dans l'app, et la connexion reste derrière (#822).
@MainActor @Test(arguments: [CheminDuSite.inscription, CheminDuSite.motDePasseOublie])
func avantLaConnexionLeSiteSOuvreDansLApp(_ chemin: String) throws {
    let parcours = try parcoursDeTest()
    parcours.ouvrirSurLeSite(chemin)
    #expect(parcours.porte.pageWeb == nil, "aucune résidence reconnue : rien à ouvrir")
    parcours.reconnue = tilleuls
    let avant = parcours.chemin
    parcours.ouvrirSurLeSite(chemin)
    #expect(parcours.porte.pageWeb?.url.absoluteString == "https://tilleuls.example.com\(chemin)")
    #expect(parcours.chemin == avant && parcours.porte.enAttente == nil)
}
