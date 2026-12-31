// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// La TV du compte (#443, serveur coprofirst#3182) : la portée servie du jeton, les routes de
// lecture du compte — et rien d'autre —, la composition des trois zones, et ses textes.

private let adresse = URL(string: "https://tilleuls.example.com")!

// MARK: - La portée

/// La portée de la réponse d'appairage se lit par le type généré, qui ne connaît que « tv » depuis le contrat
/// 3.0.0 (#464) : un jeton de portée « tv » s'accepte.
@Test func unJetonDePorteeTVSAccepte() async throws {
    let json = #"{"jeton": "secret-tv", "expire_le": "2026-12-29T10:00:00", "portee": "tv"}"#
    let transport = ServeurDuCompte(["/ecrans/appairage/jeton": json])
    let reponse = try await ServiceEcranAPI(transport: transport).interroger("code", adresse)
    guard case .jeton(let jeton, _) = reponse else {
        Issue.record("un jeton attendu : \(reponse)")
        return
    }
    #expect(jeton == "secret-tv")
}

/// Une autre portée — « ecran », que le serveur n'émet plus (coprofirst#3185), ou une inconnue —
/// ne se décode pas : refusée, elle n'ouvre jamais les lectures du compte, et la TV ne garde
/// pas le jeton (l'appairage continue d'interroger, `AppairageTV.suivre`).
@Test(arguments: ["ecran", "autre"])
func uneAutrePorteeEstRefusee(portee: String) async throws {
    let json = #"{"jeton": "secret-x", "expire_le": "2026-12-29T10:00:00", "portee": "\#(portee)"}"#
    let transport = ServeurDuCompte(["/ecrans/appairage/jeton": json])
    await #expect(throws: (any Error).self) {
        _ = try await ServiceEcranAPI(transport: transport).interroger("code", adresse)
    }
}

// MARK: - Les routes du compte

/// La TV lit les cinq routes de lecture du compte que la portée « tv » ouvre, en GET, chacune avec
/// le porteur, sous `/api` — jamais `/auth/me`, `/sondages/gestes` ni `/avis` (401, qui
/// désappaireraient la TV) — et compose les trois zones avec le registre servi.
@Test func laTVLitLesRoutesDuCompteEtRienDAutre() async throws {
    let transport = ServeurDuCompte(ServeurDuCompte.compte)
    let fil = try await ServiceEcranAPI(transport: transport).fil(adresse, jeton: "secret-tv")
    let lues = transport.requetes
    #expect(Set(lues.map(\.chemin)) == ["/flux", "/notifications", "/sondages", "/idees", "/annonces"])
    #expect(lues.allSatisfy { $0.methode == .get }, "aucune écriture")
    #expect(lues.allSatisfy { $0.autorisation == "Bearer secret-tv" })
    #expect(
        lues.allSatisfy { $0.base.hasPrefix("https://tilleuls.example.com/api") },
        "\(lues.map(\.base)) : sous `/api`, sur l'hôte de l'installation")

    #expect(fil.alertes.map(\.id) == [9], "la non lue seule")
    #expect(fil.du(.urgent).map(\.titre) == ["Fuite au parking"])
    #expect(fil.du(.epingle).map(\.titre) == ["AG le 15 janvier"], "le registre SERVI, pas la règle locale")
    #expect(fil.du(.fil).map(\.titre) == ["Ramonage"])
    #expect(fil.elements.first?.photos == ["/uploads/tickets/41-1.jpg"])
    #expect(fil.elements.first?.lien == "/tickets/41", "le lien servi")
    #expect(fil.communaute.sondage?.question == "Quel jour ?")
    #expect(fil.communaute.idee != nil && fil.communaute.annonce != nil)
}

/// Sans lien servi, la TV compose le chemin d'une affaire et d'un sondage comme l'iPhone, par
/// `CheminDuSite` (#454) : jamais une route recomposée de son côté.
@Test func sansLienServiLaTVComposeLeCheminDeLIPhone() async throws {
    var routes = ServeurDuCompte.compte
    routes["/flux"] = try #require(routes["/flux"]).replacingOccurrences(of: #""lien": "/tickets/44", "#, with: "")
    let fil = try await ServiceEcranAPI(transport: ServeurDuCompte(routes)).fil(adresse, jeton: "secret-tv")
    let ramonage = try #require(fil.elements.first { $0.titre == "Ramonage" })
    #expect(ramonage.lien == CheminDuSite.affaire(44) && ramonage.lien == "/tickets/44")
    #expect(fil.communaute.sondage?.lien == CheminDuSite.sondage(12) && CheminDuSite.sondage(12) == "/sondages/12")
}

/// Une route qui refuse le jeton (TV retirée, échue) : `sessionExpiree`, et la TV revient à
/// l'appairage.
@Test func unJetonRefuseDitLaSessionExpiree() async {
    var routes = ServeurDuCompte.compte
    routes["/idees"] = nil
    let transport = ServeurDuCompte(routes, refus: ["/idees"])
    await #expect(throws: ErreurService.sessionExpiree) {
        _ = try await ServiceEcranAPI(transport: transport).fil(adresse, jeton: "secret-tv")
    }
}

/// Une photo se lit par son chemin servi, à la racine du site (pas sous `/api`), avec le porteur.
@Test func unePhotoSeLitParSonCheminAvecLeJeton() async throws {
    let transport = ServeurDuCompte(["/uploads/tickets/41-1.jpg": "octets"])
    let donnees = try await ServiceEcranAPI(transport: transport).photo(
        "/uploads/tickets/41-1.jpg", adresse, jeton: "secret-tv")
    #expect(donnees == Data("octets".utf8))
    let lue = try #require(transport.requetes.first)
    #expect(lue.base == "https://tilleuls.example.com" && lue.autorisation == "Bearer secret-tv")
}

// MARK: - La composition

private func element(_ id: Int, _ registre: RegistreDuFil = .fil) -> ElementDuFil {
    var element = ElementDuFil(
        id: "ticket_ouvert:\(id)", type: "ticket_ouvert", date: .now, titre: "Élément \(id)", detail: nil,
        badges: [], meConcerne: false, cible: .affaire(id: id))
    element.registre = registre
    return element
}

/// Au-delà de trois urgences (la taille du bandeau), les suivantes passent au carrousel : aucune
/// n'est perdue. Le registre est celui de l'élément, servi — la TV ne le recompose pas (#442).
@Test func leBandeauTientTroisUrgences() {
    let urgents = (1...5).map { element($0, .urgent) }
    let plein = CompositionDuCompte.fil(LectureDuCompte(fil: urgents + [element(6, .epingle)]))
    #expect(plein.du(.urgent).count == CompositionDuCompte.urgencesMax)
    #expect(plein.du(.fil).map(\.id) == ["ticket_ouvert:4", "ticket_ouvert:5"], "aucune n'est perdue")
    #expect(plein.du(.epingle).map(\.id) == ["ticket_ouvert:6"])
}

/// Une tuile de chaque, dans ce que le compte voit : ni sondage clos ou archivé, ni idée archivée,
/// ni annonce conclue.
@Test func laCommunauteNePrendQueCeQuiEstOuvert() throws {
    var lu = try FilSimule.lecture()
    lu.sondages = lu.sondages.map {
        SondageResume(
            id: $0.id, question: $0.question, description: nil, clotureLe: nil, cloture: true, nbVotants: 1,
            archivee: false, creeLe: $0.creeLe)
    }
    lu.annonces = lu.annonces.filter { $0.statut != CompositionDuCompte.annonceEnCours }
    let fil = CompositionDuCompte.fil(lu)
    #expect(fil.communaute.sondage == nil, "un sondage clos n'est pas à la une")
    #expect(fil.communaute.annonce == nil, "une annonce réservée ou conclue non plus")
    #expect(fil.communaute.idee?.id == 3, "l'idée la plus soutenue, hors archives")
}

/// Un dossier (#928) : son texte est l'extrait de `meta.description`, et son `detail` servi — un
/// libellé — dit l'événement. Une autre rubrique garde son `detail`, même si elle sert cette clé.
@Test func unDossierMontreSonDescriptifEtDitLEvenement() async throws {
    let fil = try await ServiceEcranAPI(transport: ServeurDuCompte(ServeurDuCompte.compte))
        .fil(adresse, jeton: "secret-tv")
    let fuite = try #require(fil.elements.first { $0.titre == "Fuite au parking" })
    #expect(fuite.evenement == "Nouveau ticket")
    #expect(TexteDuSite.apercu(fuite.detail ?? "") == "Débit < 2 l/min & sol glissant.", "du texte brut, pas du HTML")
    let tuile = try #require(ApercuDeTuile.texte(fuite.detail, evenement: fuite.evenement))
    #expect(String(tuile.characters) == "Nouveau ticket\(Separateur.point)Débit < 2 l/min & sol glissant.")
    let actualite = try #require(fil.elements.first { $0.titre == "AG le 15 janvier" })
    #expect(actualite.detail == "<p>Salle des fêtes.</p>" && actualite.evenement == nil)
}

/// Un descriptif absent, vide ou illisible : le libellé reste le texte, comme avant, et le reste de
/// `meta` se lit.
@Test(arguments: ["", #""description": null, "#, #""description": "  ", "#, #""description": 7, "#])
func sansDescriptifLeLibelleReste(description: String) {
    var dossier = element(41)
    dossier.detail = "Mise à jour"
    dossier.poser(MetaDuFil(json: #"{\#(description)"photos_urls": ["/uploads/tickets/41-1.jpg"]}"#))
    let lu = CompositionDuCompte.fil(LectureDuCompte(fil: [dossier])).elements.first
    #expect(lu?.detail == "Mise à jour" && lu?.evenement == nil)
    #expect(lu?.photos == ["/uploads/tickets/41-1.jpg"], "le reste de `meta` se lit")
}

// MARK: - Les textes

/// L'écran du code dit où le saisir — depuis le profil, dans l'app de l'iPhone ou sur le site —,
/// et « Désappairer », où couper l'accès : Mes TV. Plus jamais le conseil ni l'Espace CS (#464).
@Test func leCodeSeSaisitDepuisLeProfil() {
    #expect(EcranDeHall.appairage.contains("votre iPhone"))
    #expect(EcranDeHall.desappairerMessage.contains("Mes TV"))
    for texte in [EcranDeHall.appairage, EcranDeHall.desappairerMessage, EcranDeHall.gestesTitre] {
        #expect(!texte.contains("conseil") && !texte.contains("Espace CS") && !texte.contains("écran de hall"))
    }
}

// MARK: - Le serveur simulé

/// Un serveur qui répond par chemin et enregistre chaque requête : aucun réseau.
private final class ServeurDuCompte: ClientTransport, @unchecked Sendable {
    struct Lue: Sendable {
        let methode: HTTPRequest.Method
        let chemin: String
        let autorisation: String?
        let base: String
    }

    private let verrou = NSLock()
    private var lues: [Lue] = []
    private let routes: [String: String]
    private let refus: Set<String>
    private let interdites: Set<String>

    init(_ routes: [String: String], refus: Set<String> = [], interdites: Set<String> = []) {
        self.routes = routes
        self.refus = refus
        self.interdites = interdites
    }

    var requetes: [Lue] { verrou.withLock { lues } }

    func send(
        _ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String
    ) async throws -> (HTTPResponse, HTTPBody?) {
        let chemin = String((request.path ?? "").split(separator: "?").first ?? "")
        verrou.withLock {
            lues.append(
                Lue(
                    methode: request.method, chemin: chemin, autorisation: request.headerFields[.authorization],
                    base: baseURL.absoluteString))
        }
        if refus.contains(chemin) { return (HTTPResponse(status: .unauthorized), nil) }
        if interdites.contains(chemin) {
            var reponse = HTTPResponse(status: .forbidden)
            reponse.headerFields[.contentType] = "application/json"
            return (reponse, HTTPBody(#"{"detail": "Accès à la communauté refusé."}"#))
        }
        guard let corps = routes[chemin] else { return (HTTPResponse(status: .notFound), nil) }
        var reponse = HTTPResponse(status: .ok)
        reponse.headerFields[.contentType] = chemin.hasPrefix("/uploads/") ? "image/jpeg" : "application/json"
        return (reponse, HTTPBody(corps))
    }

    /// Ce que sert une installation au plancher au compte d'une TV — registre compris.
    static let compte: [String: String] = [
        "/notifications": #"""
            [{"id": 9, "type": "ticket", "titre": "Votre affaire avance", "corps": "<p>Chez le prestataire.</p>",
              "lue": false, "urgente": false, "cree_le": "2026-11-29T08:00:00"},
             {"id": 8, "type": "compte", "titre": "Compte validé", "corps": "<p>Bienvenue.</p>",
              "lue": true, "urgente": false, "cree_le": "2026-11-20T08:00:00"}]
            """#,
        "/flux": #"""
            {"delai_recent_jours": 7, "items": [
              {"type": "ticket_ouvert", "id": "41", "date": "2026-11-29T07:00:00", "titre": "Fuite au parking",
               "detail": "Nouveau ticket",
               "badges": ["urgent"], "lien": "/tickets/41", "registre": "urgent",
               "meta": {"ticket_id": 41, "description": "Débit < 2 l/min & sol glissant.",
                        "photos_urls": ["/uploads/tickets/41-1.jpg"]}},
              {"type": "publication", "id": "12", "date": "2026-11-28T07:00:00", "titre": "AG le 15 janvier",
               "detail": "<p>Salle des fêtes.</p>", "lien": "/tickets/12", "registre": "epingle",
               "meta": {"ticket_id": 12, "description": "Autre texte"}},
              {"type": "ticket_mis_a_jour", "id": "44", "date": "2026-11-27T07:00:00", "titre": "Ramonage",
               "badges": ["urgent"], "lien": "/tickets/44", "registre": "fil", "meta": {"ticket_id": 44}}
            ]}
            """#,
        "/sondages": #"""
            [{"id": 12, "question": "Quel jour ?", "resultats_publics": true, "cree_le": "2026-11-20T09:00:00",
              "perimetre_libelle": "", "cloture": false, "archivee": false, "nb_votants": 29}]
            """#,
        "/idees": FixturesCommunaute.idees,
        "/annonces": FixturesCommunaute.annonces,
    ]
}

// MARK: - Un retrait relit la résidence

/// Une TV appairée sous un contrat plus ancien, retirée depuis : revenue à l'appairage, elle
/// relit la résidence telle qu'elle est servie maintenant.
@MainActor
@Test func unRetraitRelitLaResidenceAvantDeRedemanderUnCode() async {
    let ancienne = LancementTVSimule.residence(contrat: "2.17.0")
    let coffre = CoffreEnMemoire()
    MemoireEcran(coffre: coffre).ranger(.init(residence: ancienne, jeton: "jeton-tv"))
    let entree = EntreeTV(service: DecouverteFixe(LancementTVSimule.residence))
    let hall = HallTV(
        entree: entree, service: ServeurFilSimule(lecture: .success(.vide)), memoire: MemoireEcran(coffre: coffre))
    hall.retirer()
    await entree.actualisation?.value
    guard case .appairage(let residence) = hall.etape else {
        Issue.record("l'appairage reprend : \(hall.etape)")
        return
    }
    #expect(residence.versionContrat == VersionContrat.plancher.description)
}

/// Un compte que la Communauté refuse (403 avec son motif) : la zone est vide, ses alertes et
/// son Fil restent — la TV ne reste pas sur « Lecture du Fil… ».
@Test func uneCommunauteRefuseeLaisseLesAlertesEtLeFil() async throws {
    var routes = ServeurDuCompte.compte
    for refusee in ["/sondages", "/idees", "/annonces"] { routes[refusee] = nil }
    let serveur = ServeurDuCompte(routes, interdites: ["/sondages", "/idees", "/annonces"])
    let fil = try await ServiceEcranAPI(transport: serveur).fil(adresse, jeton: "secret-tv")
    #expect(fil.communaute == .vide)
    #expect(!fil.alertes.isEmpty && !fil.elements.isEmpty)
}

/// Une découverte qui sert toujours la même résidence : aucun réseau.
struct DecouverteFixe: DecouvreInstallation {
    let residence: Installation
    init(_ residence: Installation) { self.residence = residence }
    func decouvrir(_ adresse: URL) async throws -> Installation { residence }
}
