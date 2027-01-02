// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// L'Espace conseil syndical (#15) : qui le voit, son cadre, ses trois premiers
// onglets — services, relectures, gestes.

// MARK: - Les droits d'onglet (qui voit la page : `PagesOuvertesTests`, #355)

/// `moderateur` : `est_moderateur` tel que le serveur le sert au conseil et à l'administration (#136).
private func droits(_ roles: [String], statut: String? = nil, moderateur: Bool = false) -> DroitsOnglet {
    DroitsOnglet(roles: roles, role: nil, statut: statut, estModerateur: moderateur)
}

private let toutes = PagesParDefaut.toutes

/// Les pages réservées viennent de `PAGES_ROLES`, après celles de `PAGES` (générées).
@Test func lesPagesReserveesFermentLaBarre() {
    let ids = toutes.map(\.id)
    #expect(Array(ids.suffix(3)) == ["espace-cs", "admin", "delegations"])
}

// MARK: - Le cadre

@MainActor
@Test func lEspaceCSEstInscrit() {
    #expect(RegistreDesMenus.ecrans["espace-cs"] == EspaceCSView.self)
}

/// Chaque onglet inscrit est un onglet du site : un identifiant faux ne s'afficherait
/// jamais (la barre suit `OngletsDuSite`).
@MainActor
@Test func chaqueOngletInscritEstUnOngletDuSite() {
    let duSite = Set((OngletsDuSite.parPage["espace-cs"] ?? []).map(\.id))
    #expect(!duSite.isEmpty)
    for id in OngletsEspaceCS.ecrans.keys {
        #expect(duSite.contains(id), "« \(id) » : inconnu de la page espace-cs")
    }
    #expect(OngletsEspaceCS.ecrans["validations"] == OngletValidationsCS.self)
    #expect(OngletsEspaceCS.ecrans["badges"] == OngletBadgesCS.self)
    #expect(OngletsEspaceCS.ecrans["annuaire"] == OngletAnnuaireCS.self)
    #expect(OngletsEspaceCS.ecrans["fiches"] == OngletFiches.self)
    #expect(OngletsEspaceCS.ecrans["baux"] == OngletBauxCS.self)
    #expect(OngletsEspaceCS.ecrans["plan-lots"] == OngletPlanLots.self)
}

@Test func lesOngletsSuiventLOrdreDuSite() {
    let ids = OngletsDuSite.ouverts(page: "espace-cs", droits: droits(["conseil_syndical"])).map(\.id)
    // Rangés par rubrique, dans l'ordre du site (coprofirst#4363, #905).
    let attendus = ["validations", "courriels", "fiches", "baux", "plan-lots"]
        + ["badges", "materiel", "reporting", "annonces-hall", "annuaire"]
    #expect(ids == attendus)
}

@Test func chaqueOngletADesDescriptifsDuSite() {
    #expect(TablesEspaceCS.descriptifs["validations"]?.isEmpty == false)
    // Ceux qui promettent un geste laissé au site se taisent, d'UNE table (#358, #355, #402) ;
    // qu'un tu serve encore, `scripts/verifier-descriptifs.py` le juge.
    let tus = DescriptifsRelus.tus.keys.filter { $0.hasPrefix("espace-cs.") }.map { String($0.dropFirst(10)) }
    #expect(Set(tus) == ["reporting", "annonces-hall", "materiel"])
    for tu in tus { #expect(EspaceCSView.descriptifs[tu] == nil, "« \(tu) » : affiché malgré DescriptifsRelus") }
    #expect(EspaceCSView.descriptifs.count == TablesEspaceCS.descriptifs.count - tus.count)
    #expect(TablesEspaceCS.civilites.first == AnnuaireCS.civiliteParDefaut)
}

// MARK: - Les services : réalisés par les deux, sans `nil` silencieux

@Test func lesDeuxServicesRealisentLesOngletsDuConseil() {
    let _: any ServiceComptesCS = ServiceAPI()
    let _: any ServiceComptesCS = ServiceSimule(delai: .zero)
    let _: any ServiceBadgesCS = ServiceAPI()
    let _: any ServiceBadgesCS = ServiceSimule(delai: .zero)
    let _: any ServiceAnnuaireCS = ServiceAPI()
    let _: any ServiceAnnuaireCS = ServiceSimule(delai: .zero)
    let _: any ServiceReportingCS = ServiceAPI()
    let _: any ServiceReportingCS = ServiceSimule(delai: .zero)
    let _: any ServiceAnnoncesHallCS = ServiceAPI()
    let _: any ServiceAnnoncesHallCS = ServiceSimule(delai: .zero)
    let _: any ServiceCourrielsCS = ServiceAPI()
    let _: any ServiceCourrielsCS = ServiceSimule(delai: .zero)
}

// MARK: - Réponses typées depuis le contrat 1.12.0 (#55)

@Test func uneCommandeEnAttenteSeLitParSonType() async throws {
    let commandes = try await client(servant: FixturesComptesCS.commandes).getAdminCommandesAcces().ok.body.json
        .map(CommandeEnAttente.init)
    #expect(commandes.first?.demandeurNom == "Sacha Exemple" && commandes.first?.quantite == 2)
    #expect(FormatsDuSite.dateCourte(commandes.first?.creeLe) == "03/11/2026")
    #expect(try await ServiceSimule(delai: .zero).commandesEnAttente(ServiceSimule.residence) == commandes)
}

@Test func leConseilEtLeSyndicSeLisentParLeurType() async throws {
    let conseil = ConseilCS(try await client(servant: FixturesAnnuaireCS.conseil).getAdminAnnuaireCs().ok.body.json)
    #expect(conseil.membres.first?.estPresident == true && conseil.membres.first?.lien.userId == 7)
    #expect(conseil.membres.first?.etageLibelle == "2ᵉ étage", "l'étage tel que le serveur le dit")
    #expect(conseil.membres[1].etageLibelle == nil, "un libellé vide se tait")
    let syndic = SyndicCS(try await client(servant: FixturesAnnuaireCS.syndic).getAdminAnnuaireSyndic().ok.body.json)
    #expect(syndic.nomDuContrat)
    #expect(syndic.membres.first?.telephones == ["01 99 00 12 34", "01 99 00 12 35"], "servis un par un")
    #expect(AnnuaireCS.champsTelephone(syndic.membres.first?.telephones ?? []) == ["01 99 00 12 34", "01 99 00 12 35"])
}

/// Le serveur refuse un interlocuteur sans téléphone en 422 avec SA phrase — pas la liste
/// d'une erreur de validation : le client généré ne la décode pas, l'app la lit quand même.
@Test func unRefusEn422DitLaPhraseDuServeur() async throws {
    let refus = #"{"detail": "L'interlocuteur Eudes Fictif n'a pas de téléphone."}"#
    let corps = Components.Schemas.SyndicIn(membres: [])
    await #expect(throws: ErreurService.refus(.init(phrase: "L'interlocuteur Eudes Fictif n'a pas de téléphone."))) {
        _ = try await ServiceAPI().appeler {
            try await client(servant: refus, statut: .unprocessableContent).putAdminAnnuaireSyndic(body: .json(corps))
        }
    }
}

// MARK: - Comptes & accès

@MainActor
@Test func approuverEtRejeterRetirentDeLaFile() async throws {
    let service = ServiceSimule(delai: .zero)
    let etat = EtatComptesCS()
    await etat.charger(service, ServiceSimule.residence)
    let premier = try #require(etat.comptes.first)
    let annonce = try await etat.valider(premier, accueil: AccueilArrivant(), service, ServiceSimule.residence)
    #expect(annonce?.texte.hasPrefix("Compte activé — 1 lot rattaché.") == true, "la phrase du serveur")
    #expect(annonce?.texte.contains(TextesComptesCS.accueilEnvoye) == true, "« Nouvel Arrivant » lance l'accueil")
    #expect(!etat.comptes.contains(premier))
    let commande = try #require(etat.commandes.first)
    #expect(try await etat.traiter(commande, accepter: nil, service, ServiceSimule.residence) == "Commande rejetée")
    #expect(!etat.commandes.contains(commande))
    // Relu : le serveur (simulé) ne les sert plus.
    await etat.charger(service, ServiceSimule.residence)
    #expect(!etat.comptes.contains(premier))
}

@MainActor
@Test func unCompteDejaTraiteRendLaPhraseDuServeur() async throws {
    let service = ServiceSimule(delai: .zero)
    let etat = EtatComptesCS()
    await etat.charger(service, ServiceSimule.residence)
    let compte = try #require(etat.comptes.first)
    _ = try await service.traiterCompte(compte.id, valider: true, lotsDuNom: nil, dans: ServiceSimule.residence)
    await #expect(throws: ErreurService.refus(.init(phrase: "Compte déjà traité"))) {
        _ = try await etat.rejeter(compte, service, ServiceSimule.residence)
    }
}

/// L'avertissement du serveur reste un avertissement : l'app ne compose plus « Compte
/// activé. », elle montre l'`annonce` avec son ton (#55).
@MainActor
@Test func laValidationMontreLAnnonceDuServeurAvecSonTon() async throws {
    let service = ServiceSimule(delai: .zero)
    let etat = EtatComptesCS()
    await etat.charger(service, ServiceSimule.residence)
    let sansLot = try #require(etat.comptes.first { $0.id == 502 })
    let annonce = try await etat.valider(sansLot, accueil: nil, service, ServiceSimule.residence)
    #expect(annonce == PhraseAvis(texte: "Compte activé. ⚠️ Aucun lot trouvé dans l'import.", ton: .warning))
    let avis = AvisDuGeste()
    if let annonce { avis.dire(annonce) }
    #expect(avis.ton == .warning && avis.texte?.contains("Aucun lot") == true)
}

@Test func lesCodesSeDecoupentCommeSurLeSite() {
    #expect(EtatComptesCS.codes("4521, 417D5927;  9 ") == ["4521", "417D5927", "9"])
    #expect(EtatComptesCS.codes("  ").isEmpty, "laisser vide accepte sans rien créer")
}

// MARK: - Badges & télécommandes

@Test func laRechercheCherchePartoutSansAccents() {
    #expect(Recherche.contientTousLesMots(["4521", "Céleste Inventé", "Logement 12"], "celeste 12"))
    #expect(!Recherche.contientTousLesMots(["4521", "Alix Exemple", nil], "celeste"))
    #expect(Recherche.contientTousLesMots(["x"], "  "))
}

@Test func leParcSimuleMeleBadgesEtTelecommandes() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence)
    #expect(Set(parc.map(\.type)) == Set(TypeAcces.allCases))
    #expect(Set(parc.map(\.id)).count == parc.count, "un identifiant par type et par numéro")
}

/// « Par porteur » lit le rang SERVI (nom puis prénom), jamais `porteur_nom` qui commence
/// par le prénom (#55), et lui SEUL (#659) : un badge du lot, sans détenteur, se range par
/// son nom parmi les autres, l'entreprise d'un prestataire aussi (coprofirst-ios#690) ; le
/// serveur place déjà le stock en dernier.
@Test func leParcSeRangeParLeRangDuPorteur() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence).sorted(by: AccesDuParc.parPorteur)
    #expect(parc.dropLast(2).map(\.porteurNom)
        == ["Ascenseurs Fictif", "Basile Fictif", "Alix Exemple", "Alix Exemple", "Désirée Modèle", "Céleste Inventé"])
    #expect(Set(parc.suffix(2).map(\.porteurNom)) == ["—", "En stock"], "les deux lignes sans personne, en fin")
    #expect(parc.suffix(2).allSatisfy { $0.porteurId == nil })
}

/// L'API simulée sert le nom que le serveur sert, jamais un nom vide (#661) : sans personne
/// à nommer, « — » pour un accès qui a un lot, « En stock » sans lot
/// (`noms_des_porteurs`, coprofirst v3.153.2).
@Test func leParcSimuleNommeChaqueLigneCommeLeServeur() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence)
    #expect(parc.allSatisfy { !$0.porteurNom.isEmpty }, "aucun nom vide")
    let sansPersonne = parc.filter { $0.porteurId == nil && !$0.porteurSansCompte && !$0.parUnPrestataire }
    #expect(sansPersonne.filter { $0.lotLibelle == nil }.map(\.porteurNom) == ["En stock"])
    #expect(sansPersonne.filter { $0.lotLibelle != nil }.map(\.porteurNom) == ["—"])
}

/// « Sans compte » se lit dans le champ servi (contrat 3.10.0, #659), jamais dans le nom.
@Test func unPorteurSansCompteSeLitDansLeChampServi() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence)
    #expect(parc.filter(\.porteurSansCompte).map(\.id) == ["vigik-6"])
}

/// L'exception du conseil, son commentaire et le prestataire se lisent dans les champs servis
/// (contrat 3.14.0, #3702, coprofirst-ios#690 ; par le type généré depuis v3.158.1, #686), une
/// liste à la fois.
@Test func lExceptionLeCommentaireEtLePrestataireSeLisentDansLesChampsServis() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence)
    #expect(parc.filter(\.exceptionCS).map(\.id) == ["vigik-1"])
    #expect(parc.compactMap(\.commentaire) == ["Ouvre aussi le Bât. B : accès au local vélos, décidé en réunion."])
    #expect(parc.first { $0.id == "vigik-1" }?.commentaire != nil, "le commentaire de SON badge")
    #expect(parc.filter(\.parUnPrestataire).map(\.id) == ["telecommande-9"])
}

/// Sans les champs (une liste qui ne les sert pas) : ni pastille ni commentaire ; un
/// commentaire vide ou blanc n'en est pas un, rien ne s'affiche (coprofirst#3702).
@Test func auPlancherNiExceptionNiCommentaireNiPrestataire() throws {
    let plancher = #"""
        [{"id": 1, "code": "4521", "porteur_id": 21, "porteur_nom": "Alix Exemple", "porteur_rang": 0,
          "porteur_cle": "c21",
          "lot_id": null, "lot_libelle": null, "perimetre_cible": [], "perimetre_libelle": "", "statut": "actif",
          "chez_locataire": false, "cree_le": "2026-06-11T09:00:00Z"}]
        """#
    let lu = try #require(FixturesBadgesCS.lu(.vigik, json: plancher).first)
    #expect(!lu.exceptionCS && lu.commentaire == nil && !lu.parUnPrestataire)
    let vide = plancher.replacingOccurrences(of: #""statut""#, with: #""commentaire": "", "statut""#)
    #expect(try FixturesBadgesCS.lu(.vigik, json: vide).first?.commentaire == nil)
    let blanc = plancher.replacingOccurrences(of: #""statut""#, with: #""commentaire": "  \n ", "statut""#)
    #expect(try FixturesBadgesCS.lu(.vigik, json: blanc).first?.commentaire == nil, "un commentaire blanc")
}

/// Les écarts des télécommandes (contrat 3.14.0, #3702), l'exception du conseil, le commentaire
/// et le prestataire (3.14.0), et ce qu'un écart cite sans lot (3.15.0, #691) se lisent SANS
/// porte ni relecture du corps depuis le plancher v3.158.1 (#686). Un plancher qui redescendrait
/// sous 3.15.0 rouvrirait une route absente et des champs jetés : il faudrait remettre la porte
/// et la greffe d'abord.
@Test func lePlancherServeLesEcartsDuParcSansPorte() async throws {
    #expect(VersionContrat.plancher >= VersionContrat(3, 15, 0), "porte et greffe retirées au plancher v3.158.1")
    let service = ServiceSimule(delai: .zero)
    #expect(try await service.ecarts(.telecommande, ServiceSimule.residence).map(\.code) == ["tc_prestataire_archive"])
    let objets = try await service.ecarts(.telecommande, ServiceSimule.residence).flatMap(\.objets)
    #expect(objets == ["télécommande TC-0050"], "ce qu'un écart cite sans lot, par le type généré")
}

/// Un écart du parc cite ses lots (ou le code de l'accès) sous son message, comme le site.
@Test func unEcartDuParcCiteSesLots() async throws {
    let ecarts = try await ServiceSimule(delai: .zero).ecarts(.vigik, ServiceSimule.residence)
    #expect(ecarts.map(\.lots) == [["12", "21"], []])
    #expect(ecarts.map(\.objets) == [[], ["badge 7731"]])
    #expect(ecarts.map(ConstatsDuLot.citation) == ["Lots 12, 21", "badge 7731"])
}

/// « Lot » ne précède que des lots ; les objets sans lot suivent, après le point du site
/// (`ConstatsLots.svelte`, #691) ; rien quand le constat ne cite rien.
@Test func uneCitationNePrefixeQueLesLots() {
    let cite = { (lots: [String], objets: [String]) in
        ConstatsDuLot.citation(ConstatDuLot(code: "c", gravite: "info", message: "m", lots: lots, objets: objets))
    }
    #expect(cite(["31"], []) == "Lot 31")
    let melee = cite(["110", "112"], ["télécommande TC-0003"])
    #expect(melee == "Lots 110, 112" + Separateur.point + "télécommande TC-0003")
    #expect(cite([], ["télécommande TC-0003", "badge 7731"]) == "télécommande TC-0003, badge 7731")
    #expect(cite([], []) == nil)
}

/// `objets` se lit par le type généré (contrat 3.15.0, au plancher depuis v3.158.1, #686) ;
/// absent, aucun objet — ce qu'il cite reste dans `lots`.
@Test func lesObjetsDUnEcartSeLisentParLeTypeGenere() throws {
    let json = #"[{"code": "a", "gravite": "info", "message": "m", "lots": ["12"], "objets": ["badge 7731"]},"#
        + #"{"code": "b", "gravite": "info", "message": "m"}]"#
    let lus = try Relecture.generee([Components.Schemas.Constat].self, json: json).map(ConstatDuLot.init)
    #expect(lus.map(\.objets) == [["badge 7731"], []])
    #expect(lus.map(ConstatsDuLot.citation) == ["Lot 12" + Separateur.point + "badge 7731", nil])
}

/// Ce qu'un accès ouvre se dit par le lieu SERVI (`perimetre_libelle`, #130), jamais par
/// ses codes (« bat:2 », démo, 08/11/2026, #64) ; plus aucun repli sur l'arbre (#87).
@Test func ceQuUnAccesOuvreSeDitParSonLibelle() async throws {
    let parc = try await ServiceSimule(delai: .zero).parc(ServiceSimule.residence)
    let premier = try #require(parc.first { $0.id == "vigik-1" })
    #expect(premier.lieu == "Bât. A", "le lieu servi")
}

// MARK: - Annuaire CS & Syndic

@Test func unSeulPresidentUnSeulPrincipal() {
    let conseil = ConseilCS(membres: [MembreConseil(estPresident: true), MembreConseil(), MembreConseil()])
    #expect(conseil.avecPresident(2).membres.map(\.estPresident) == [false, false, true])
    #expect(conseil.avecPresident(nil).membres.allSatisfy { $0.estPresident == false })
    let syndic = SyndicCS(membres: [MembreSyndic(nom: "A"), MembreSyndic(nom: "B", estPrincipal: true)])
    #expect(syndic.avecPrincipal(0).membres.map(\.estPrincipal) == [true, false])
    #expect(syndic.deplace(1, de: -1).membres.map(\.nom) == ["B", "A"])
    #expect(syndic.deplace(1, de: 1) == syndic, "le dernier ne descend pas")
}

@Test func lesTelephonesFontLAllerRetour() {
    #expect(AnnuaireCS.champsTelephone([]) == [""], "au moins un champ")
    #expect(AnnuaireCS.champTelephone([" 01 99 00 00 01 ", "", "01 99 00 00 02"]) == "01 99 00 00 01,01 99 00 00 02")
    #expect(AnnuaireCS.champTelephone(["  "]) == nil)
}

@Test func leJourDeLAGPartALaFormeDuServeur() throws {
    let date = try #require(FormatsDuSite.lire("2026-06-12"))
    #expect(FormatsDuSite.jourISO(date) == "2026-06-12", "le jour de l'AG part par le format commun (#346)")
}

@MainActor
@Test func enregistrerUneFicheNeuveLaNumerote() async throws {
    let service = ServiceSimule(delai: .zero)
    let etat = EtatAnnuaireCS()
    await etat.charger(service, ServiceSimule.residence)
    var conseil = try #require(etat.conseil.valeur)
    conseil.membres.append(MembreConseil(genre: "Mme", prenom: "Nouvelle", nom: "Fiche"))
    try await etat.enregistrer(conseil, service, ServiceSimule.residence)
    let relu = try #require(etat.conseil.valeur)
    #expect(relu.membres.count == conseil.membres.count)
    #expect(relu.membres.last?.id != nil, "le serveur numérote")

    var syndic = try #require(etat.syndic.valeur)
    syndic.nomSyndic = "Saisi à la main"
    try await etat.enregistrer(syndic, service, ServiceSimule.residence)
    #expect(etat.syndic.valeur?.nomSyndic == "Cabinet Exemple Gestion", "ce que le serveur a retenu : le contrat")
}

/// Le nom saisi se rapproche d'un inscrit et d'un logement — le SERVEUR le dit (#55), par le prénom et le
/// nom : `RapprochementServiTests` (#907).
@Test func unNomSaisiSeRapprocheParLeServeur() async throws {
    let service = ServiceSimule(delai: .zero)
    let trouve = try await service.rapprochement(
        nom: "Exemple", prenom: "Alix", localiser: true, userId: nil, dans: ServiceSimule.residence)
    #expect(
        trouve == Rapprochement(
            userId: 7, inscrit: "Alix EXEMPLE", batimentId: 1, batimentNom: "A", etage: 2,
            etageLibelle: "2ème étage"))
    let sansLogement = try await service.rapprochement(
        nom: "Exemple", prenom: "Alix", localiser: false, userId: nil, dans: ServiceSimule.residence)
    #expect(
        sansLogement == Rapprochement(userId: 7, inscrit: "Alix EXEMPLE"),
        "un interlocuteur du syndic n'a pas de logement")
    let inconnu = try await service.rapprochement(
        nom: "Inconnu",
        prenom: nil, localiser: true, userId: nil, dans: ServiceSimule.residence)
    #expect(inconnu == .init())
    let lu = try await client(servant: FixturesAnnuaireCS.rapprochementExemple)
        .getAdminAnnuaireRapprochement(query: .init(nom: "Exemple")).ok.body.json
    #expect(Rapprochement(lu) == trouve)
}

/// Le lot d'un accès se lit tel que le serveur le nomme (`lot_libelle`, par `nom_du_lot` et dans la langue de
/// la requête : « Logement 12 », « Place 104 »), sans être recomposé ; la recherche du parc le trouve (#728).
@Test func leLotDunAccesSeLitTelQueServiEtSeCherche() throws {
    let parc = try FixturesBadgesCS.parcLu()
    let noms = Set(parc.compactMap(\.lotLibelle))
    #expect(noms.isSuperset(of: ["Logement 12", "Place 104"]))
    #expect(noms.allSatisfy { !$0.contains("—") && !$0.hasPrefix("Lot ") }, "l'ancienne composition ne revient pas")
    let place = try #require(parc.first { $0.lotLibelle == "Place 104" })
    #expect(Recherche.contientTousLesMots([place.code, place.porteurNom, place.lotLibelle], "place 104"))
    #expect(!Recherche.contientTousLesMots([place.code, place.porteurNom, place.lotLibelle], "parking 104"))
}
