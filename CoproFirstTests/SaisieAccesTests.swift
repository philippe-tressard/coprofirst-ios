// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing

@testable import CoproFirst

// #943 : la saisie d'un accès du parc, jugée sur le corps qui PART — c'est lui qui donne ou retire un droit
// d'accès. Une clé absente et un `0` ne disent pas la même chose. Personnes inventées : les fixtures.

private let installation = ServiceSimule.residence

/// Le corps en JSON, tel que le client généré l'encode.
private func envoye(_ saisie: SaisieAcces) throws -> [String: Any] {
    try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(saisie.corps)) as? [String: Any])
}

private func lus() async throws -> (parc: [String: AccesDuParc], propositions: PropositionsAcces) {
    let service = ServiceSimule(delai: .zero)
    let parc = try await service.parc(installation)
    return (
        Dictionary(uniqueKeysWithValues: parc.map { ($0.id, $0) }),
        try await service.propositionsDAcces(installation))
}

/// Ouvrir puis enregistrer sans rien toucher, sur CHAQUE accès du parc : personne ne le perd, rien ne s'efface.
@Test func enregistrerSansRienToucherNeReprendLeBadgeAPersonne() async throws {
    let service = ServiceSimule(delai: .zero)
    let parc = try await service.parc(installation)
    let baux = try await service.bauxDuConseil(installation)
    for acces in parc {
        let saisie = SaisieAcces(acces, baux: baux)
        #expect(!saisie.incomplete, "\(acces.id) s'enregistre tel quel")
        _ = try await service.enregistrer(saisie, numero: acces.numero, dans: installation)
    }
    let apres = try await service.parc(installation)
    #expect(apres.count == parc.count)
    for (avant, devenu) in zip(parc, apres) {
        #expect(devenu.id == avant.id && devenu.code == avant.code && devenu.statut == avant.statut)
        #expect(
            [devenu.porteurId, devenu.lotId, devenu.prestataireId, devenu.bailId]
                == [avant.porteurId, avant.lotId, avant.prestataireId, avant.bailId], "\(avant.id) : mêmes mains")
        #expect(devenu.chezLocataire == avant.chezLocataire, "\(avant.id) : chez le locataire ou non")
        #expect(devenu.personneExterieure?.nom == avant.personneExterieure?.nom, "\(avant.id)")
        #expect(Set(devenu.perimetreCible) == Set(avant.perimetreCible), "\(avant.id) : mêmes portes")
        #expect(devenu.commentaire == avant.commentaire && devenu.exceptionCS == avant.exceptionCS, "\(avant.id)")
    }
}

/// Un compte l'a en main, absent des listes proposées : il y reste, et rien d'autre ne se lie.
@Test func unDetenteurAbsentDesListesResteDansLeCorps() async throws {
    let (parc, lus) = try await lus()
    let compte = try #require(parc["vigik-1"])
    #expect(!lus.detenteurs.comptes.contains { $0.id == compte.porteurId })
    let corps = try envoye(SaisieAcces(compte, baux: lus.baux))
    #expect(corps["porteur_id"] as? Int == 21 && corps["lot_id"] as? Int == 12)
    #expect(corps["bail_id"] == nil, "aucun bail à reprendre : rien ne se dit")
    #expect(corps["prestataire_id"] as? Int == 0)
    #expect(corps["perimetre_cible"] as? [String] == ["bat_a", "copropriete"])
    #expect(corps["exception_cs"] as? Bool == true && corps["sans_personne_exterieure"] as? Bool == false)
    #expect(corps["note_occupant"] as? String == "" && corps["ticket_numero"] == nil)

    let prestataire = try #require(parc["telecommande-9"])
    #expect(!lus.detenteurs.prestataires.contains { $0.id == prestataire.prestataireId })
    let parti = try envoye(SaisieAcces(prestataire, baux: lus.baux))
    #expect(parti["prestataire_id"] as? Int == 40 && parti["lot_id"] as? Int == 0)
    #expect(parti["porteur_id"] == nil)
}

private func bail(_ id: Int, lot: Int, compte: Int?, statut: String = "actif", nom: String? = "Alix MODÈLE") -> Bail {
    Bail(
        id: id, lotId: lot, statut: statut, locataireId: compte, dateEntree: "2026-01-01", objets: [],
        locataireNomServi: nom)
}

private func acces(lot: Int? = 21, porteur: Int? = nil, bail: Int? = nil, chez: Bool = false) -> AccesDuParc {
    var acces = AccesDuParc(
        type: .vigik, numero: 7, code: "4521", porteurNom: "—", porteurRang: 0, porteurId: porteur, statut: "actif",
        chezLocataire: chez)
    acces.lotId = lot
    acces.bailId = bail
    return acces
}

/// Remis au locataire avant que le badge ne connaisse son bail : il y gagne le bail, et reste chez lui. Un bail
/// terminé, sans nom, ou d'un autre compte ne le reçoit pas.
@Test func leLocataireQuiLAEnMainSeRetrouveParSonBail() throws {
    let baux = [
        bail(30, lot: 21, compte: 22, statut: "termine"), bail(31, lot: 21, compte: nil, nom: " "),
        bail(32, lot: 21, compte: 22),
    ]
    let corps = try envoye(SaisieAcces(acces(chez: true), baux: baux))
    #expect(corps["bail_id"] as? Int == 32 && corps["porteur_id"] == nil && corps["lot_id"] as? Int == 21)
    #expect(SaisieAcces(acces(porteur: 22), baux: baux).bail == 32, "son compte le désigne")
    let autre = SaisieAcces(acces(porteur: 40), baux: baux)
    #expect(autre.bail == nil && autre.porteur == 40)
    #expect(SaisieAcces(acces(), baux: baux).bail == nil, "au lot, et non chez le locataire")
    #expect(SaisieAcces(acces(bail: 99), baux: baux).bail == 99, "le sien, même absent des baux lus")
}

/// Le remettre en stock le reprend à tout le monde, la personne extérieure comprise.
@Test func enStockIlNEstPlusAPersonne() async throws {
    let (parc, lus) = try await lus()
    var chez = SaisieAcces(acces(bail: 32, chez: true), baux: [bail(32, lot: 21, compte: 22)])
    chez.detenteur = .stock
    let rendu = try envoye(chez)
    for cle in ["bail_id", "porteur_id", "lot_id", "prestataire_id"] { #expect(rendu[cle] as? Int == 0, "\(cle)") }

    var confie = SaisieAcces(try #require(parc["telecommande-5"]), baux: lus.baux)
    #expect(confie.detenteur == .personne && confie.personne.nom == "Camille EXEMPLE")
    confie.detenteur = .stock
    let efface = try envoye(confie)
    #expect(efface["sans_personne_exterieure"] as? Bool == true && efface["personne_exterieure"] == nil)
}

/// Vider un champ se dit : absent, le serveur garderait l'ancien.
@Test func unChampVidePartVide() async throws {
    let (parc, lus) = try await lus()
    var saisie = SaisieAcces(try #require(parc["vigik-1"]), baux: lus.baux)
    (saisie.portes, saisie.commentaire, saisie.exceptionCS, saisie.dossier) = ([], " \n", false, " TK-241422 ")
    let corps = try envoye(saisie)
    #expect(corps["perimetre_cible"] as? [String] == [])
    #expect(corps["commentaire"] as? String == "" && corps["exception_cs"] as? Bool == false)
    #expect(corps["ticket_numero"] as? String == "TK-241422")
}

/// Un état né après cette version reste celui du serveur : il ne part pas.
@Test func unEtatInconnuNePartPas() throws {
    var inconnu = acces()
    inconnu.statut = "retire"
    #expect(try envoye(SaisieAcces(inconnu, baux: []))["statut"] == nil)
    #expect(try envoye(SaisieAcces(acces(), baux: []))["statut"] as? String == "actif")
}

/// À l'enregistrement, rien à délier : « aucun » est une clé absente — un `0` y nommerait un lot qui n'existe pas.
@Test func unAccesNeufNeDelieRien() throws {
    var auLot = SaisieAcces()
    (auLot.code, auLot.lot) = (" 9001 ", 15)
    let corps = try envoye(auLot)
    #expect(corps["code"] as? String == "9001" && corps["lot_id"] as? Int == 15)
    for cle in ["porteur_id", "bail_id", "prestataire_id", "personne_exterieure"] {
        #expect(corps[cle] == nil, "\(cle)")
    }
    #expect(corps["perimetre_cible"] as? [String] == [] && corps["statut"] as? String == "actif")

    var aQui = SaisieAcces()
    (aQui.code, aQui.porteur) = ("9002", 21)
    #expect(try envoye(aQui)["lot_id"] == nil)

    var entreprise = auLot
    (entreprise.detenteur, entreprise.prestataire) = (.prestataire, 4)
    let parti = try envoye(entreprise)
    #expect(parti["prestataire_id"] as? Int == 4 && parti["lot_id"] == nil && parti["porteur_id"] == nil)
}

@Test func leLocataireDUnAutreLotNeLAPlus() throws {
    let baux = [bail(31, lot: 21, compte: 22), bail(32, lot: 12, compte: 23)]
    var saisie = SaisieAcces(acces(chez: true), baux: baux)
    #expect(saisie.enMain == .bail(31))
    saisie.changer(lot: 12, baux: baux)
    #expect(saisie.enMain == .personne && saisie.lot == 12)
    #expect(try envoye(saisie)["bail_id"] as? Int == 0, "il lui est repris")
    #expect(saisie.locatairesProposes(baux).map(\.id) == [32])
    // Un compte locataire du nouveau lot l'a par son bail.
    saisie.confier(a: .compte(22), baux: baux)
    saisie.changer(lot: 21, baux: baux)
    #expect(saisie.enMain == .bail(31))
    // Sans lot choisi, celui du locataire devient le sien.
    saisie.changer(lot: nil, baux: baux)
    saisie.confier(a: .bail(32), baux: baux)
    #expect(saisie.lot == 12)
}

@Test func ceQuiManqueSelonLeDetenteur() {
    #expect(SaisieAcces().detenteurs == [.lot, .personne, .prestataire], "jamais en stock d'ici")
    #expect(SaisieAcces(acces(), baux: []).detenteurs == SaisieAcces.Detenteur.allCases)
    var saisie = SaisieAcces(acces(lot: nil), baux: [])
    #expect(saisie.detenteur == .stock && !saisie.incomplete)
    saisie.code = " "
    #expect(saisie.incomplete)
    saisie.code = "4521"
    saisie.detenteur = .prestataire
    #expect(saisie.incomplete)
    saisie.detenteur = .personne
    (saisie.personne.fonction, saisie.personne.nom) = ("Infirmière", "Camille EXEMPLE")
    #expect(saisie.incomplete, "l'accès reste au lot : il en faut un")
    saisie.lot = 21
    #expect(!saisie.incomplete)
    saisie.detenteur = .lot
    saisie.lot = nil
    #expect(saisie.incomplete)
    saisie.porteur = 22
    #expect(!saisie.incomplete)
}

/// Les portes : au rang servi, puis celles déjà ouvertes qui n'y sont plus ; vidées, rien ne revient d'office.
@Test func lesPortesSontCellesDuType() async throws {
    let (_, lus) = try await lus()
    #expect(lus.portes(.vigik, ouvertes: ["bat_a"]).map(\.code) == ["copropriete", "bat_a", "bat_b", "jardin"])
    #expect(lus.portes(.telecommande, ouvertes: ["bat_a"]).map(\.code) == ["parking", "bat_a"])
    #expect(lus.portes(.telecommande, ouvertes: ["disparu"]).last?.libelle == ReplisServis.valeur)
    #expect(lus.suitLeLot(.vigik) && !lus.suitLeLot(.telecommande))
    let libre = PropositionsAcces(
        ouvertures: [:], arbre: lus.arbre, baux: [], lots: [], natures: [:], detenteurs: lus.detenteurs)
    #expect(libre.portes(.vigik, ouvertes: []).count > 4, "sans restriction servie, tout l'arbre")

    func apres(_ portes: Set<String>, _ touchee: String) -> Set<String> {
        var saisie = SaisieAcces()
        saisie.portes = portes
        saisie.basculer(touchee, lus.arbre)
        return saisie.portes
    }
    #expect(apres(["copropriete", "bat_a"], "copropriete") == ["bat_a"])
    #expect(apres([], "copropriete") == ["copropriete"])
    #expect(apres(["bat_a"], "bat_a") == [], "jamais « toute la copropriété » d'office")
    #expect(apres(["bat_a"], "jardin") == ["bat_a", "jardin"])
    #expect(apres(["copropriete", "bat_a"], "jardin") == ["bat_a", "jardin"])
    #expect(apres(["bat_a/hall"], "bat_a") == ["bat_a"], "une rangée plate : le bâtiment remplace ses espaces")
}

@Test func lAutreTypeNeGardePasLesPortesDuPremier() {
    var saisie = SaisieAcces()
    saisie.portes = ["bat_a"]
    saisie.changer(type: .vigik)
    #expect(saisie.portes == ["bat_a"])
    saisie.changer(type: .telecommande)
    #expect(saisie.portes.isEmpty)
}

/// Les lots de la nature de l'accès d'abord, leur copropriétaire devant.
@Test func lesLotsPassentParNaturePuisParCoproprietaire() {
    func lot(_ id: Int, _ rang: Int?) -> LotDuParc {
        LotDuParc(id: id, titre: "Lot \(id)", coproprietaire: rang == nil ? nil : "Alix MODÈLE", rang: rang)
    }
    let lus = PropositionsAcces(
        ouvertures: [:], arbre: ArbreDesPerimetres([]), baux: [], lots: [lot(1, nil), lot(2, 1), lot(3, 0)],
        natures: [1: "appartement", 2: "appartement", 3: "parking"],
        detenteurs: DetenteursPossibles(utilisateurs: [], prestataires: []))
    #expect(lus.lots(pour: .vigik).map(\.id) == [2, 1, 3])
    #expect(lus.lots(pour: .telecommande).map(\.id) == [3, 2, 1])
    #expect(lot(2, 1).libelle == "Alix MODÈLE\(Separateur.tiret)Lot 2" && lot(1, nil).libelle == "Lot 1")
}

// MARK: - Les routes : ce qui part, et le classeur reçu

@Test func lesDeuxServicesRealisentLesGestesDuParc() {
    let _: any ServiceGestesDuParc = ServiceAPI()
    let _: any ServiceGestesDuParc = ServiceSimule(delai: .zero)
}

/// Un accès neuf se poste à son type, un accès corrigé à son numéro ; la clé du porteur devenu revient.
@Test func chaqueGesteVaASaRoute() async throws {
    let rendu = try #require(
        try JSONSerialization.jsonObject(with: Data(FixturesBadgesCS.telecommandes.utf8)) as? [[String: Any]])
    let premier = String(bytes: try JSONSerialization.data(withJSONObject: rendu[0]), encoding: .utf8) ?? ""
    let serveur = ServeurParMethode([
        "POST /acces/admin/telecommande": (.created, premier),
        "PATCH /acces/admin/telecommande/3": (.ok, premier),
        "DELETE /acces/admin/telecommande/3": (.noContent, ""),
    ])
    let service = ServiceAPI(transport: { _ in serveur })
    var saisie = SaisieAcces()
    saisie.changer(type: .telecommande)
    (saisie.code, saisie.lot) = ("TC-0042", 104)
    #expect(try await service.enregistrer(saisie, numero: nil, dans: installation) == "compte:21")
    #expect(try await service.enregistrer(saisie, numero: 3, dans: installation) == "compte:21")
    let acces = try #require(FixturesBadgesCS.parcLu().first { $0.id == "telecommande-3" })
    try await service.supprimer(acces, dans: installation)
    #expect(
        serveur.routes == [
            "POST /acces/admin/telecommande", "PATCH /acces/admin/telecommande/3", "DELETE /acces/admin/telecommande/3",
        ])
    let parti = try #require(serveur.corps(de: "PATCH /acces/admin/telecommande/3"))
    let corps = try #require(try JSONSerialization.jsonObject(with: parti) as? [String: Any])
    #expect(corps["code"] as? String == "TC-0042")
    #expect(corps["lot_id"] as? Int == 104)
}

/// Un refus dit la phrase du serveur, celle du 422 comprise (un dossier que personne ne connaît).
@Test func unRefusDuParcDitSaPhrase() async throws {
    let phrase = "Aucun ticket ne porte le numéro TK-1"
    let serveur = ServeurParMethode([
        "PATCH /acces/admin/vigik/1": (.unprocessableContent, #"{"detail": "\#(phrase)"}"#)
    ])
    await #expect {
        _ = try await ServiceAPI(transport: { _ in serveur }).enregistrer(
            SaisieAcces(), numero: 1, dans: installation)
    } throws: { ErreurService.depuis($0).phrase == phrase }
}

/// Le classeur, sous le type que le serveur dit (Excel) comme sous celui que le contrat annonce (octets) : les
/// octets s'écrivent tels quels, là où le lancement suivant les efface.
@Test(arguments: [
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "application/octet-stream",
])
func leClasseurSEcritOuLeLancementSuivantLEfface(type: String) async throws {
    let service = ServiceAPI(transport: { _ in ServeurDeClasseur(type: type) })
    let fichier = try await service.classeur(.telecommande, dans: installation)
    defer { try? FileManager.default.removeItem(at: fichier) }
    #expect(try Data(contentsOf: fichier) == Data("PK-classeur".utf8))
    #expect(fichier.pathExtension == "xlsx" && fichier.lastPathComponent.hasPrefix("telecommande-"))
    #expect(fichier.deletingLastPathComponent().lastPathComponent == Fichiers.Copie.consultees.rawValue)
}

@Test func unExportRefuseNEcritRien() async {
    let serveur = ServeurParMethode([
        "GET /acces/admin/vigik/export.xlsx": (.forbidden, #"{"detail": "Réservé au conseil"}"#)
    ])
    await #expect {
        _ = try await ServiceAPI(transport: { _ in serveur }).classeur(.vigik, dans: installation)
    } throws: { ErreurService.depuis($0).phrase == "Réservé au conseil" }
}

private struct ServeurDeClasseur: ClientTransport {
    let type: String
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws
        -> (HTTPResponse, HTTPBody?) {
        var reponse = HTTPResponse(status: .ok)
        reponse.headerFields[.contentType] = type
        return (reponse, HTTPBody("PK-classeur"))
    }
}

// MARK: - Le parc après un geste

/// Le porteur de l'accès enregistré s'ouvre ; la recherche ne s'efface que si elle le cacherait.
@Test func lePorteurDevenuSeMontre() throws {
    let parc = try FixturesBadgesCS.parcLu()
    var pli = PliDuParc()
    pli.recherche = "4521"
    pli.montrer("compte:21", dans: parc)
    #expect(pli.recherche == "4521", "il y répond : la recherche reste")
    #expect(pli.ouvert(pli.groupes(parc)) == "compte:21")
    pli.montrer("stock", dans: parc)
    #expect(pli.recherche.isEmpty, "elle le cachait")
    #expect(pli.ouvert(pli.groupes(parc)) == "stock")
}
