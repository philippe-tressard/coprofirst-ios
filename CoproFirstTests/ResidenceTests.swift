// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Ma résidence et l'Annuaire (#12).

// MARK: - Inscription et service du menu

@MainActor
@Test func laResidenceEtLAnnuaireSontInscrits() {
    #expect(RegistreDesMenus.ecrans["residence"] == ResidenceView.self)
    #expect(RegistreDesMenus.ecrans["annuaire"] == AnnuaireView.self)
}

/// Les deux réalisations du service portent le service du menu : une conformité qui
/// manquerait laisserait l'écran vide sans que rien ne le dise. Vérifiée à la
/// compilation (les affectations) et à l'exécution (le pont depuis `ServiceCoproFirst`).
@Test func lesDeuxServicesPortentLeServiceDuMenu() {
    let api: any ServiceResidence = ServiceAPI()
    let simule: any ServiceResidence = ServiceSimule(delai: .zero)
    let annuaires: [any ServiceAnnuaire] = [ServiceAPI(), ServiceSimule(delai: .zero)]
    #expect(api is ServiceAPI && simule is ServiceSimule && annuaires.count == 2)
    let services: [any ServiceCoproFirst] = [ServiceAPI(), ServiceSimule(delai: .zero)]
    for service in services {
        #expect(service.residence != nil)
        #expect(service.annuaire != nil)
    }
}

// MARK: - Onglets réservés (la table générée du site, #30)

private func droits(statut: String?, _ roles: String...) -> DroitsOnglet {
    DroitsOnglet(profil: ProfilResidence(statut: statut, roles: roles, libelleLogement: nil))
}

private func ids(_ onglets: [OngletDuSite]) -> [String] { onglets.map(\.id) }

@Test func unLocataireNeVoitQueLaFiche() {
    let locataire = droits(statut: "locataire", "résident")
    #expect(ids(OngletsResidence.ouverts(locataire, accesReglement: true)) == ["fiche"])
    #expect(locataire.locataire)
}

@Test func unProprietaireVoitLeCarnetEtLeReglement() {
    let proprietaire = droits(statut: "copropriétaire_résident", "résident", "propriétaire")
    #expect(ids(OngletsResidence.ouverts(proprietaire, accesReglement: true)) == ["fiche", "carnet", "reglement"])
    #expect(!proprietaire.cs)
}

/// Chaque onglet ouvert a son écran : un onglet que l'app ne sait pas rendre ne
/// s'affiche pas, plutôt que d'ouvrir la Fiche sous un autre nom.
@Test func chaqueOngletDuSiteASonEcran() {
    let cs = DroitsOnglet(
        profil: ProfilResidence(statut: nil, roles: ["conseil_syndical"], libelleLogement: nil, estModerateur: true))
    #expect(cs.cs && cs.proprioOuCS)
    for onglet in OngletsResidence.ouverts(cs, accesReglement: true) {
        #expect(OngletResidence(rawValue: onglet.id) != nil, "« \(onglet.id) » sans écran")
    }
    #expect(OngletsResidence.ouverts(DroitsOnglet(profil: nil), accesReglement: true).count == 1, "profil inconnu")
}

/// L'administration n'a pas ouvert l'assistant : l'onglet se masque. Tant qu'elle n'a
/// pas répondu (`nil`), il reste — un lien reçu avant ne serait pas renvoyé ailleurs.
@Test func leReglementSeMasqueQuandLAccesEstFerme() {
    let proprietaire = droits(statut: "copropriétaire_bailleur", "propriétaire")
    #expect(ids(OngletsResidence.ouverts(proprietaire, accesReglement: false)) == ["fiche", "carnet"])
    #expect(ids(OngletsResidence.ouverts(proprietaire, accesReglement: nil)).contains("reglement"))
}

// MARK: - Fiche

@Test func laFicheDitLeMandatEchuEtLaReconduction() throws {
    let jour = try #require(FormatsDuSite.lire("2026-06-30"))
    #expect(TextesResidence.mandat(jour, echu: true) == " —\u{00A0}mandat échu depuis le 30/06/2026")
    #expect(TextesResidence.mandat(jour, echu: false) == " —\u{00A0}mandat jusqu'au 30/06/2026")
    #expect(TextesResidence.echeance(jour, reconduit: true) == " —\u{00A0}échéance 30/06/2026 (reconduit tacitement)")
    #expect(TextesResidence.echeance(nil, reconduit: true).isEmpty)
}

/// La gouttière : la date de `fmtDate`, l'année sur deux chiffres, comme `fmtDateCompacte` du site.
@Test func laGouttiereDitLAnneeSurDeuxChiffres() throws {
    let jour = try #require(FormatsDuSite.lire("2026-04-02"))
    #expect(FormatsDuSite.dateCompacte(jour, dans: .fr) == "2 avr. 26")
    #expect(FormatsDuSite.dateCompacte(jour, dans: .en) == "2 Apr 26")
}

@Test func lesAnnexesSeRangentSousLeurFiche() {
    let contenu = Apercu.contenuFiche
    #expect(contenu.annexes(deRegle: 1).map(\.id) == [40])
    #expect(contenu.annexes(deDocument: 11).map(\.id) == [41])
    #expect(contenu.annexes(deRapport: 5).isEmpty)
    #expect(contenu.libelleBatiment(1) == "Bât. A")
    #expect(contenu.libelleBatiment(nil) == "Copropriété")
    #expect(contenu.libelleBatiment(99) == "Bât. ?")
}

/// Une fiche jamais saisie (`GET /copropriete` en 404, `COPROPRIETE_ABSENTE`) est l'état vide
/// du site, « Résidence non configurée », pas une erreur à réessayer (#645). Toute autre
/// panne de la fiche reste une erreur.
@Test func uneFicheJamaisSaisieEstAbsenteSansErreur() async throws {
    let residence = Installation(
        adresse: URL(string: "https://fiche.test")!, nom: "Résidence", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description)
    let servi = ServiceAPI(transport: { _ in TransportParRoute(corps: ["/documents": "[]"]) })
    let contenu: ContenuFiche? = try await servi.fiche(residence)
    #expect(contenu == nil, "404 de /copropriete : la fiche est absente")
    let enPanne = ServiceAPI(transport: { _ in TransportFixe(corps: "{}", statut: .internalServerError) })
    await #expect(throws: ErreurService.self) { _ = try await enPanne.fiche(residence) }
}

// MARK: - Carnet

/// Les groupes sont SERVIS (#936) : ni leur ordre, ni leur titre, ni leur compte ne se refont.
@Test func leCarnetGardeLesGroupesDuServeur() throws {
    let entree = { (jour: String, suite: String) in
        """
        {"date": "\(jour)", "libelle": "Entretien", "origine": "contrat", "categorie_libelle": "",
        "perimetre_libelle": ""\(suite)}
        """
    }
    let json = """
        {"total": 4, "annees": ["2026"], "entrees": [], "groupes": [
        {"equipement": "zz", "equipement_libelle": "Portail", "entrees": [
        \(entree("2099-01-01", ", \"a_venir\": true")),
        \(entree("2026-03-02", ", \"alerte\": \"visite attendue\"")), \(entree("2025-01-01", ", \"alerte\": \"\""))]},
        {"equipement": null, "equipement_libelle": "Sans équipement rattaché", "entrees": [
        \(entree("2099-01-01", ", \"a_venir\": true"))]}]}
        """
    let carnet = ContenuCarnet(try Relecture.generee(Components.Schemas.CarnetLu.self, json: json))
    #expect(carnet.groupes.map(\.titre) == ["Portail", TextesCarnet.sansEquipement])
    #expect(carnet.groupes.map(\.entrees.count) == [3, 1])
    #expect(carnet.groupes.map(\.visitesAttendues) == [1, 0])
    let recents = carnet.groupes.map { $0.lePlusRecent.map(FormatsDuSite.date) }
    #expect(recents == ["2 mars 2026", nil], "le dernier fait passé ; un contrat à venir n'en est pas un")
}

@Test func leCarnetSimuleSeRangeCommeCeluiDuServeur() {
    let carnet = Apercu.contenuCarnet
    #expect(carnet.groupes.map(\.titre) == ["Toiture", "Chaufferie", "Ascenseur", TextesCarnet.sansEquipement])
    #expect(carnet.enAlerte.map(\.libelle) == ["Contrat d'entretien de l'ascenseur"])
    #expect(TextesCarnet.visitesAttendues(1) == "1 visite attendue")
    #expect(TextesCarnet.visitesAttendues(3) == "3 visites attendues")
}

/// L'alerte du carnet est UNE phrase, le compte en gras par sa variable (#624) : l'anglais garde
/// son ordre (« 3 expected visits past their due date: », la phrase entière du site).
@Test(arguments: [
    (Langue.fr, "⚠️ 3 visites attendues dont l'échéance est dépassée :", "3 visites attendues"),
    (Langue.en, "⚠️ 3 expected visits past their due date:", "3 expected visits"),
])
func lAlerteDuCarnetEstUnePhraseEntiere(langue: Langue, phrase: String, enGras: String) {
    let alerte = TextesCarnet.echeanceDepassee(3, dans: langue)
    #expect(String(alerte.characters) == phrase)
    let grasses = alerte.runs.filter { $0.inlinePresentationIntent == .stronglyEmphasized }
    #expect(grasses.map { String(alerte[$0.range].characters) } == [enGras])
}

/// Le carnet est typé par le contrat 1.5.0 (`CarnetLu`) : décodé comme le client,
/// branché par `EntreeCarnet(_:)` — un champ inconnu ne le casse pas, un champ absent
/// reste vide.
@Test func leCarnetSeLitDepuisLeJSONDuServeur() throws {
    let json = """
        {"total": 1, "annees": ["2026"], "groupes": [], "entrees": [{"date": "2026-05-02", "libelle": "Ramonage",
        "origine": "intervention", "categorie_libelle": "Entretien", "perimetre_libelle": "Bâtiment A",
        "detail": "", "perimetre": ["bat_a"], "lien": "/prestataires", "inconnu": 3}]}
        """
    let entrees = try Relecture.generee(Components.Schemas.CarnetLu.self, json: json).entrees.map(EntreeCarnet.init)
    #expect(entrees.first?.libelle == "Ramonage")
    #expect(entrees.first?.equipement == nil)
    #expect(entrees.first?.jour != nil)
    #expect(entrees.first?.aVenir == false, "a_venir absent : le contrat a commencé")
}

/// Un contrat qui n'a pas commencé (#259) : `a_venir` est SERVI — l'app le lit tel quel,
/// même quand la date lui semblerait passée ; elle ne le recalcule jamais.
@Test func unContratAVenirSeLitCommeLeServeurLeDit() throws {
    let json = """
        {"total": 2, "annees": ["2020"], "groupes": [], "entrees": [
        {"date": "2020-01-01", "libelle": "Contrat d'entretien", "origine": "contrat", "categorie_libelle": "",
        "perimetre_libelle": "", "a_venir": true},
        {"date": "2099-01-01", "libelle": "Autre contrat", "origine": "contrat", "categorie_libelle": "",
        "perimetre_libelle": "", "a_venir": false}]}
        """
    let entrees = try Relecture.generee(Components.Schemas.CarnetLu.self, json: json).entrees.map(EntreeCarnet.init)
    #expect(entrees.map(\.aVenir) == [true, false])
    #expect(TextesCarnet.aVenir == "À venir", "le libellé du site (`CarnetEntretien.svelte`)")
}

// MARK: - Règlement

@Test func lesExtraitsSeLisentAvecCeQueLeCodeAVerifie() {
    let question = Apercu.question
    #expect(question.verifies == 2)
    #expect(question.extraitsReglement.count == 2 && question.extraitsAG.count == 1)
    // L'acte, la rubrique et la page, joints par le séparateur du site : insécable après le tiret.
    #expect(question.extraits.first?.origine == "Règlement de copropriété —\u{00A0}Chapitre II —\u{00A0}p. 14")
    #expect(question.extraits[1].origine == "Art. 4", "sans acte ni page : la référence donnée")
}

/// Un avis à renvois se lit par ses fondements — le règlement, puis les AG —, un avis
/// d'avant section après section ; le ton du verdict est servi, sa teinte générée.
@Test func unAvisARenvoisSeLitParSesFondements() {
    let question = Apercu.question
    #expect(question.avecRenvois)
    #expect(question.fondements.compactMap(\.renvoi) == ["R1", "R2", "AG1"])
    #expect(!Apercu.questionAvant.avecRenvois)
    #expect(question.badgeDuVerdict == "badge-orange")
    #expect(Apercu.questionAvant.badgeDuVerdict == "badge-red")
    var inconnu = question
    inconnu.verdictTon = "incertain"
    #expect(inconnu.badgeDuVerdict == TablesReglement.badgeDuVerdictInconnu, "un ton inconnu se lit incertain")
    #expect(TextesAvis.sansExtrait(["R3"]) == "Renvoi sans extrait —\u{00A0}à vérifier\u{00A0}: R3.")
    #expect(TextesAvis.sansExtrait(["R3", "AG2"]).hasPrefix("Renvoi sans extraits"))
}

@Test func uneQuestionPoseeRevientEnTete() async throws {
    let service = ServiceSimule(delai: .zero)
    let posee = try await service.poser("Puis-je fermer mon balcon ?", dans: ServiceSimule.residence)
    let (_, questions) = try await service.reglement(ServiceSimule.residence)
    #expect(questions.first?.id == posee.id)
    #expect(questions.first?.question == "Puis-je fermer mon balcon ?")
}

// MARK: - Annuaire

@Test func lAnnuaireSeLitDepuisLeJSONDuServeur() throws {
    let json = """
        {"cs": {"ag_annee": 2025, "ag_date": "2025-06-20", "membres": [
          {"id": 1, "genre": "Mme", "prenom": "Alix", "nom": "Exemple", "nom_affiche": "Alix EXEMPLE",
           "batiment_nom": "A", "est_gestionnaire_site": false, "est_president": true, "etage": 2,
           "etage_libelle": "2ᵉ étage"}]},
         "syndic": {"nom_syndic": "Cabinet", "nom_syndic_source": "contrat", "adresse": "",
          "membres": [{"id": 9, "genre": "", "prenom": "Elsa", "nom": "Gestion", "nom_affiche": "Elsa GESTION",
           "telephone": "01 02, 01 02 , 06 07", "telephones": ["01 02", "06 07"], "est_principal": true}]},
         "whatsapp_url": null}
        """
    // Typé par le contrat 1.5.0 (`AnnuaireLu`) : décodé comme le client, branché par `Annuaire(_:)`.
    let annuaire = Annuaire(try Relecture.generee(Components.Schemas.AnnuaireLu.self, json: json))
    #expect(annuaire.cs.membres.first?.estPresident == true)
    // La civilité puis le nom SERVI (`nom_affiche`, #135), comme la carte du site.
    #expect(annuaire.cs.membres.first?.nomComplet == "Mme Alix EXEMPLE")
    #expect(annuaire.syndic.membres.first?.telephones == ["01 02", "06 07"], "un doublon ne s'affiche qu'une fois")
    #expect(annuaire.syndic.membres.first?.initiales == "EG")
}

@Test func leConseilSeGroupeParBatimentSansBatimentEnDernier() {
    let groupes = Apercu.annuaire.groupesCS
    #expect(groupes.map(\.batiment) == ["A", "B", nil])
    #expect(groupes.first?.membres.count == 2)
}

/// Contrat 1.14.0 : l'aperçu de la carte lit la réponse SANS ses renvois, et l'avis dit
/// les renvois sans extrait — servis par l'API, jamais recalculés par l'app (#60).
@Test func uneQuestionAuReglementLitSesRenvoisServis() throws {
    let json = """
        {"id": 7, "texte_id": 1, "question": "Q ?", "reponse": "<p>Oui [R1], sauf [R2].</p>",
        "reponse_sans_renvois": "<p>Oui, sauf.</p>", "renvois_sans_extrait": ["R2"], "verdict": "oui",
        "verdict_libelle": "Oui", "verdict_ton": "succes", "texte_en_vigueur": true,
        "cree_le": "2026-11-10T08:00:00", "extraits": [{"citation": "C", "verifie": true, "renvoi": "R1"}]}
        """
    let lue = try Relecture.generee(Components.Schemas.QuestionReglementRead.self, json: json)
    let question = QuestionReglement(lue: lue)
    #expect(question.reponseSansRenvois == "<p>Oui, sauf.</p>")
    #expect(question.renvoisSansExtrait == ["R2"])
    #expect(question.extraits.count == 1)
    #expect(question.verdictTon == "succes" && question.badgeDuVerdict == "badge-green")
    #expect(question.avecRenvois && question.extraits.first?.renvoi == "R1")
}

/// Le lieu d'un extrait vient du serveur — acte, rubrique, page —, jamais du modèle.
@Test func unExtraitLitSaRubriqueEtSonRenvoiServis() throws {
    let json = """
        {"id": 8, "texte_id": 1, "question": "Q ?", "reponse": "<p>Non [AG1].</p>",
        "reponse_sans_renvois": "<p>Non.</p>", "renvois_sans_extrait": [], "verdict": "non",
        "verdict_libelle": "Non", "verdict_ton": "danger", "texte_en_vigueur": true,
        "cree_le": "2026-11-10T08:00:00", "extraits": [{"citation": "C", "verifie": true, "renvoi": "AG1",
        "source": "ag", "acte": "AG du 3 mai 2025", "rubrique": "Résolution 4", "page": "p. 2"}]}
        """
    let lue = try Relecture.generee(Components.Schemas.QuestionReglementRead.self, json: json)
    let question = QuestionReglement(lue: lue)
    #expect(question.extraitsAG.first?.rubrique == "Résolution 4")
    #expect(question.fondements.first?.origine == "AG du 3 mai 2025 —\u{00A0}Résolution 4 —\u{00A0}p. 2")
}

// MARK: - Une origine du carnet que l'app ne connaît pas encore (#444)

@Test func uneOrigineInconnueDuCarnetSeLitTelleQueServie() throws {
    let servie = #"""
    {"date":"2026-11-28","libelle":"Visite","origine":"visite",
     "categorie_libelle":"Toiture","perimetre_libelle":"Bâtiment A"}
    """#
    let lue = try JSONDecoder().decode(Components.Schemas.EntreeCarnetLue.self, from: Data(servie.utf8))
    let entree = EntreeCarnet(lue)
    #expect(entree.origine == "visite")
    #expect(entree.libelle == "Visite")
}
