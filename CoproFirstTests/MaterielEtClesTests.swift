// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

// Espace CS › « Matériel & clés » (#910, coprofirst#4362) : l'entrée, au plancher depuis v4.82.4 (#897), les
// règles de la carte lues sur ce que le serveur sert, et ce qui part pour chaque geste.

private func residence(contrat: String? = VersionContrat.plancher.description) -> Installation {
    Installation(
        adresse: URL(string: "https://materiel.test")!, nom: "Résidence", aUnLogo: false, versionContrat: contrat)
}

private let conseil = DroitsOnglet(roles: ["conseil_syndical"], role: nil, statut: nil, estModerateur: true)

private func fiches() throws -> [ObjetCommun] { try FixturesMateriel.lus().objets }
private func fiche(_ repere: String) throws -> ObjetCommun {
    try #require(try fiches().first { $0.repere == repere })
}

// MARK: - L'entrée : au plancher, sans porte ; le cadre garde la porte d'un onglet au-dessus

/// Le plancher sert « Matériel & clés » (v4.82.4, #897) : l'onglet s'offre à toute installation, sans porte.
@MainActor
@Test func lOngletSOffreATouteInstallation() {
    let page = EspaceCSView.page
    let ouverts = OngletsDuSite.ouverts(page: "espace-cs", droits: conseil)
    #expect(ouverts.contains { $0.id == "materiel" }, "la table du site le déclare")
    #expect(page.portes.isEmpty, "plus aucun onglet de l'Espace CS au-dessus du plancher")
    #expect(page.servis(ouverts, par: residence()).map(\.id) == ouverts.map(\.id))
    #expect(OngletsEspaceCS.ecrans["materiel"] == OngletMateriel.self)
}

/// La porte d'un onglet au-dessus du plancher, que le CADRE tient (`PageAOnglets.portes`) : posée ici sur
/// « materiel », elle ne l'offre qu'à l'installation qui la sert, et rien d'autre ne bouge.
@MainActor
@Test(arguments: [("5.0.0", true), ("6.1.0", true), ("4.99.0", false), (nil, false)])
func unOngletDerriereUnePorteNeSOffreQuAQuiLaSert(contrat: String?, offert: Bool) {
    var page = EspaceCSView.page
    page.portes = ["materiel": VersionContrat(5, 0, 0)]
    let ouverts = OngletsDuSite.ouverts(page: "espace-cs", droits: conseil)
    let servis = page.servis(ouverts, par: residence(contrat: contrat)).map(\.id)
    #expect(servis.contains("materiel") == offert)
    #expect(servis.filter { $0 != "materiel" } == ouverts.map(\.id).filter { $0 != "materiel" })
    // Un lien ou une mémoire qui demande l'onglet à une installation qui ne le sert pas : sans erreur, le premier de
    // sa rubrique, les Badges (#905) — le premier de la page tant que rien ne dit sa rubrique.
    let barre = page.servis(ouverts, par: residence(contrat: contrat))
    #expect(CadreAOnglets.actif("materiel", dans: barre, page: ouverts)?.id == (offert ? "materiel" : "badges"))
    #expect(CadreAOnglets.actif("materiel", dans: barre)?.id == (offert ? "materiel" : "validations"))
}

@Test func lesDeuxServicesRealisentLeMateriel() {
    let _: any ServiceMateriel = ServiceAPI()
    let _: any ServiceMateriel = ServiceSimule(delai: .zero)
}

// MARK: - Les règles de la carte, sur les champs servis

@Test func repliéeLaCarteOffreLeGesteDuMoment() throws {
    // À sa place : « Je prends » ; la tournée la réclame : « Vu ».
    let toit = try fiche("C-01")
    #expect(toit.gesteDuMoment == .prendre)
    #expect(toit.vuDuMoment)
    // Le lecteur en a un en main : « Je rends » le SIEN, même s'il en reste un à prendre.
    let local = try fiche("C-02")
    #expect(local.gesteDuMoment == .rendre(try #require(local.sorties.first { $0.moi })))
    #expect(!local.vuDuMoment)
    // En panne : on ne le prend pas d'un appui. Tout dehors, chez un autre : rien à faire d'un appui.
    #expect(try fiche("M-01").gesteDuMoment == nil)
    #expect(try fiche("M-02").gesteDuMoment == nil)
    // Aux Archives, aucun geste — ni la tournée.
    let rangee = try fiche("C-09")
    #expect(rangee.gesteDuMoment == nil)
    #expect(!rangee.vuDuMoment)
    #expect(rangee.gestesDeLaPlace.isEmpty)
}

@Test func deplieeLaCarteOffreLesGestesDuSite() throws {
    #expect(try fiche("C-01").gestesDeLaPlace == [.prendre, .confier, .vu, .introuvable])
    // Une clé ne tombe pas en panne ; un matériel, si — et « Réparé » quand il l'est.
    #expect(try fiche("M-01").gestesDeLaPlace == [.prendre, .confier, .vu, .introuvable, .repare])
    // Plus rien à sa place : il ne reste que la panne à déclarer.
    #expect(try fiche("M-02").gestesDeLaPlace == [.panne])
    var perdue = try fiche("C-01")
    perdue.perdus = 1
    perdue.disponibles = 0
    #expect(perdue.gestesDeLaPlace == [.retrouve])

    let local = try fiche("C-02")
    let mien = try #require(local.sorties.first { $0.moi })
    let autre = try #require(local.sorties.first { !$0.moi })
    #expect(local.gestes(de: mien) == [.rendre, .confier, .autreDate, .perdu])
    #expect(local.gestes(de: autre) == [.rendre, .prendre, .confier, .autreDate, .perdu])
    // « Rendu » principal : le mien d'abord ; sinon le premier sorti quand plus rien n'est à sa place.
    #expect(local.sortiePrincipale == mien)
    #expect(try fiche("M-02").sortiePrincipale?.nom == "Sacha Témoin")
    #expect(try fiche("C-01").sortiePrincipale == nil)
}

@Test func lesPastillesDisentLEtatServi() throws {
    #expect(try fiche("C-01").pastilles.map(\.nom) == ["etat", "tournee", "ouvre"])
    #expect(try fiche("C-01").pastilles.first?.libelle == "À sa place")
    // Plusieurs exemplaires : ce qu'il reste, et le retard d'un seul suffit.
    let local = try fiche("C-02")
    #expect(local.pastilles.map(\.nom) == ["etat", "retard"])
    #expect(local.pastilles.first?.libelle == TextesMateriel.reste(1, sur: 3))
    #expect(try fiche("M-01").pastilles.first == PastilleObjet(libelle: "En panne", badge: "badge-orange", nom: "etat"))
    // Archivée, la tournée ne se réclame plus.
    #expect(try fiche("C-09").pastilles.map(\.nom) == ["etat"])
    // Un état qu'une installation plus récente servirait : sa phrase de repli, jamais le code.
    var neuve = try fiche("C-01")
    neuve.etat = "en_revision"
    #expect(neuve.pastilles.first?.libelle == ReplisServis.etat)
}

@Test func leFiltreLitCeQuiEstServi() throws {
    let toutes = try fiches().filter { !$0.archivee }
    func reperes(_ filtre: FiltreObjets) -> [String] { filtre.retenus(toutes).map(\.repere) }
    #expect(reperes(FiltreObjets(nature: .materiel)) == ["M-01", "M-02"])
    #expect(reperes(FiltreObjets(suivi: .enMain)) == ["C-02", "M-02"])
    #expect(reperes(FiltreObjets(suivi: .enRetard)) == ["C-02"])
    #expect(reperes(FiltreObjets(suivi: .aVerifier)) == ["C-01"])
    #expect(reperes(FiltreObjets(suivi: .aRegler)) == ["M-01"])
    #expect(reperes(FiltreObjets(nature: .consommable)) == ["S-01", "S-02", "S-03"])
    #expect(reperes(FiltreObjets(suivi: .epuise)) == ["S-02"])
    // La recherche lit le repère, le nom, le rangement, ce qu'elle ouvre, la note — et qui l'a.
    #expect(reperes(FiltreObjets(recherche: "sacha")) == ["M-02"])
    #expect(reperes(FiltreObjets(recherche: "velos crochet")) == ["C-01", "C-02"])
    #expect(reperes(FiltreObjets(recherche: "syndic")) == ["C-01"])
    #expect(reperes(FiltreObjets(nature: .cle, suivi: .enMain, recherche: "ascenseurs")) == ["C-02"])
}

@Test func uneListeVideDitPourquoi() throws {
    let toutes = try fiches()
    let actifs = toutes.filter { !$0.archivee }
    let archives = toutes.filter(\.archivee)
    #expect(VideMateriel.pour(FiltreObjets(), actifs: actifs, archives: archives) == nil)
    #expect(VideMateriel.pour(FiltreObjets(), actifs: [], archives: []) == .aucun)
    #expect(VideMateriel.pour(FiltreObjets(), actifs: [], archives: archives) == .toutArchive)
    #expect(VideMateriel.pour(FiltreObjets(recherche: "loge"), actifs: actifs, archives: archives) == .rienHorsArchives)
    #expect(VideMateriel.pour(FiltreObjets(recherche: "zzz"), actifs: actifs, archives: archives) == .rien)
}

// MARK: - Ce qui part

private let rendu = #"""
    {"id": 2, "nature": "cle", "repere": "C-02", "libelle": "Local technique", "quantite": 3, "perdus": 0,
     "disponibles": 1, "etat": "disponible", "a_verifier": false, "ouvre_libelle": "", "en_panne": false,
     "archivee": false, "rangement": "Crochet 2", "rangement_lieu": "",
     "cree_le": "2025-06-12T08:35:00Z",
     "sorties": [{"id": 77, "genre": "compte", "nom": "Camille EXEMPLE", "moi": true,
                  "pris_le": "2026-12-30T10:00:00Z", "retour_prevu": "2027-01-09"}]}
    """#

private func envoye(_ serveur: ServeurParMethode, _ route: String) throws -> [String: Any] {
    let corps = try #require(serveur.corps(de: route))
    return try #require(try JSONSerialization.jsonObject(with: corps) as? [String: Any])
}

@Test func jePrendsNEnvoieRienEtLitLeJourRendu() async throws {
    let serveur = ServeurParMethode(["POST /materiel/2/prendre": (.ok, rendu)])
    let service = ServiceAPI(transport: { _ in serveur })
    let objet = try await service.agir(.prendre(objet: 2, de: nil), dans: residence())
    // Ni jour ni exemplaire : le serveur choisit ; le jour annoncé est celui qu'il REND (le 9, pas « dans 7 jours »).
    #expect(try envoye(serveur, "POST /materiel/2/prendre").isEmpty)
    #expect(
        AnnonceObjet.phrase(.prendre(objet: 2, de: nil), rendu: objet)
            == TextesMateriel.annonceRetour("C-02", FormatsDuSite.date("2027-01-09")))
    // Des mains d'un autre : son exemplaire, nommé.
    _ = try await service.agir(.prendre(objet: 2, de: 21), dans: residence())
    #expect(try envoye(serveur, "POST /materiel/2/prendre")["detention_id"] as? Int == 21)
}

@Test func laGardePermanentePartEnNullExplicite() async throws {
    let serveur = ServeurParMethode(["PATCH /materiel/prets/77": (.ok, rendu)])
    let service = ServiceAPI(transport: { _ in serveur })
    _ = try await service.agir(.retour(sortie: 77, .permanent), dans: residence())
    var corps = try envoye(serveur, "PATCH /materiel/prets/77")
    // Le contrat EXIGE la clé : absente, le serveur répondrait 422.
    #expect(corps.keys.sorted() == ["retour_prevu"])
    #expect(corps["retour_prevu"] is NSNull)
    _ = try await service.agir(.retour(sortie: 77, .le("2027-02-01")), dans: residence())
    corps = try envoye(serveur, "PATCH /materiel/prets/77")
    #expect(corps["retour_prevu"] as? String == "2027-02-01")
}

/// Introuvable, retrouvé, en panne, réparé : la route de chacun, et ce qu'il envoie (#932).
@Test func perduRetrouveEtPanneEnvoientLeurSeulChamp() async throws {
    let serveur = ServeurParMethode([
        "POST /materiel/2/perdre": (.ok, rendu), "POST /materiel/2/retrouver": (.ok, rendu),
        "PATCH /materiel/2": (.ok, rendu),
    ])
    let service = ServiceAPI(transport: { _ in serveur })
    let residence = residence()
    // Un exemplaire à sa place : aucun exemplaire nommé. Celui de quelqu'un : le sien.
    _ = try await service.agir(.perdre(objet: 2, sortie: nil), dans: residence)
    #expect(try envoye(serveur, "POST /materiel/2/perdre").isEmpty)
    _ = try await service.agir(.perdre(objet: 2, sortie: 77), dans: residence)
    #expect(try envoye(serveur, "POST /materiel/2/perdre")["detention_id"] as? Int == 77)
    _ = try await service.agir(.retrouver(objet: 2), dans: residence)
    #expect(serveur.routes.last == "POST /materiel/2/retrouver")
    #expect(serveur.corps(de: "POST /materiel/2/retrouver") == nil, "aucun corps")
    // La panne est un champ de la fiche, et le seul qui part.
    for enPanne in [true, false] {
        _ = try await service.agir(.panne(objet: 2, enPanne), dans: residence)
        let corps = try envoye(serveur, "PATCH /materiel/2")
        #expect(corps.keys.sorted() == ["en_panne"])
        #expect(corps["en_panne"] as? Bool == enPanne)
    }
}

@Test func confierNEnvoieQuUnDestinataire() async throws {
    let serveur = ServeurParMethode(["POST /materiel/2/confier": (.ok, rendu)])
    let service = ServiceAPI(transport: { _ in serveur })
    var saisie = SaisieRemise()
    saisie.compte = 12
    saisie.genre = .exterieur
    #expect(saisie.remise(de: nil) == nil, "il manque la fonction et le nom")
    saisie.personne.fonction = " Jardinier "
    saisie.personne.nom = "Sacha Témoin"
    saisie.retour.permanent = true
    let remise = try #require(saisie.remise(de: nil))
    _ = try await service.agir(.confier(objet: 2, remise), dans: residence())
    var corps = try envoye(serveur, "POST /materiel/2/confier")
    // Le compte choisi AVANT ne part pas ; la garde permanente se dit, sans jour.
    #expect(corps.keys.sorted() == ["personne_exterieure", "sans_retour"])
    #expect((corps["personne_exterieure"] as? [String: Any])?["fonction"] as? String == "Jardinier")
    #expect(corps["sans_retour"] as? Bool == true)

    saisie.genre = .compte
    saisie.retour = SaisieRetour(permanent: false, jour: try #require(FormatsDuSite.lire("2027-03-04")))
    let passee = try #require(saisie.remise(de: Detention(id: 21, nom: "Ascenseurs Démo")))
    _ = try await service.agir(.confier(objet: 2, passee), dans: residence())
    corps = try envoye(serveur, "POST /materiel/2/confier")
    #expect(corps.keys.sorted() == ["detention_id", "retour_prevu", "utilisateur_id"])
    #expect(corps["utilisateur_id"] as? Int == 12)
    #expect(corps["detention_id"] as? Int == 21)
    #expect(corps["retour_prevu"] as? String == "2027-03-04")
}

@Test func laCorrectionNEnvoieQueCeQuiAChange() async throws {
    let serveur = ServeurParMethode(["PATCH /materiel/1": (.ok, rendu)])
    let service = ServiceAPI(transport: { _ in serveur })
    let toit = try fiche("C-01")
    var saisie = SaisieObjet(toit)
    #expect(saisie.correction(de: toit).vide, "rien de touché : rien à envoyer")
    saisie.rangement = "Armoire du conseil, crochet 3"
    _ = try await service.corriger(1, saisie.correction(de: toit), dans: residence())
    var corps = try envoye(serveur, "PATCH /materiel/1")
    // Ni ce qu'elle ouvre, ni ses photos, ni sa note : le site les a peut-être posés.
    #expect(corps.keys.sorted() == ["rangement"])
    saisie = SaisieObjet(toit)
    saisie.note = "  "
    _ = try await service.corriger(1, saisie.correction(de: toit), dans: residence())
    corps = try envoye(serveur, "PATCH /materiel/1")
    // Une note vidée s'EFFACE : `null` explicite, que le type généré aurait tu.
    #expect(corps.keys.sorted() == ["note"])
    #expect(corps["note"] is NSNull)
}

@Test func uneFicheNeuveSeContenteDUnNomEtDUnRangement() async throws {
    var saisie = SaisieObjet(nature: .materiel, rangement: "Local jardin")
    #expect(saisie.incomplete(correction: false))
    saisie.libelle = "Brouette"
    #expect(!saisie.incomplete(correction: false))
    #expect(saisie.incomplete(correction: true), "corrigée, une fiche garde un repère")
    saisie.quantite = NatureObjet.materiel.quantites.upperBound + 1
    #expect(saisie.incomplete(correction: false))
    saisie.quantite = 2
    let serveur = ServeurParMethode(["POST /materiel": (.created, rendu)])
    _ = try await ServiceAPI(transport: { _ in serveur }).ajouter(saisie, dans: residence())
    let corps = try envoye(serveur, "POST /materiel")
    // Le repère vide ne part pas : le serveur pose le suivant de la série.
    #expect(corps.keys.sorted() == ["libelle", "nature", "quantite", "rangement"])
    #expect(corps["nature"] as? String == "materiel")
}

/// La borne se tient par type (#946) : 99 exemplaires d'une clé ou d'un matériel, comme le serveur
/// (`gestes._exiger_quantite`) et le site (`QUANTITE_MAX`) ; un stock va de 0, épuisé, à celle du contrat
/// (`STOCK_MAX`, #927).
/// Si elle change, la règle du serveur a pu changer aussi : la relire avant de toucher à ce test.
@Test(arguments: NatureObjet.allCases) func laQuantiteSeBorneParType(nature: NatureObjet) {
    #expect(LimitesMateriel.quantiteMax == 999)
    var saisie = SaisieObjet(nature: nature, rangement: "Local jardin")
    saisie.libelle = "Cave"
    let bornes =
        switch nature {
        case .cle, .materiel: [(0, true), (1, false), (99, false), (100, true)]
        case .consommable: [(0, false), (1, false), (999, false), (1000, true)]
        }
    for (quantite, refusee) in bornes {
        saisie.quantite = quantite
        #expect(saisie.incomplete(correction: false) == refusee, "\(nature) \(quantite)")
    }
}

@Test func unRefusDitLaPhraseDuServeur() async throws {
    let phrase = "Cet exemplaire est déjà rendu : rafraîchissez la page."
    let serveur = ServeurParMethode(["POST /materiel/prets/22/rendre": (.conflict, #"{"detail": "\#(phrase)"}"#)])
    let service = ServiceAPI(transport: { _ in serveur })
    await #expect(throws: ErreurService.self) {
        try await service.agir(.rendre(sortie: 22), dans: residence())
    }
    do {
        _ = try await service.agir(.rendre(sortie: 22), dans: residence())
    } catch {
        #expect(ErreurService.depuis(error).phrase == phrase)
    }
}

@Test func lesEtiquettesSeDemandentParFicheOuParNature() async throws {
    let serveur = ServeurParMethode([:])
    let service = ServiceAPI(transport: { _ in serveur })
    _ = try? await service.etiquettes(.objet(4), dans: residence())
    #expect(serveur.parametres(de: "GET /materiel/etiquettes.pdf") == ["objet_id": "4"])
    _ = try? await service.etiquettes(.nature(.cle), dans: residence())
    #expect(serveur.parametres(de: "GET /materiel/etiquettes.pdf") == ["nature": "cle"])
    _ = try? await service.etiquettes(.toutes, dans: residence())
    #expect(serveur.parametres(de: "GET /materiel/etiquettes.pdf").isEmpty)
}

/// Un mot français, deux notions (#559) : la « Note » d'une fiche est une remarque (« Note », la clé
/// « Note|fiche » du site, coprofirst#4379) ; celle d'un avis reste « Rating ». Deux clés, et le français
/// de la seconde reste « Note » — jamais sa clé brute.
@Test func laNoteDUneFicheNEstPasLaNoteDUnAvis() {
    #expect(Langue.texte(TextesMateriel.noteDeFiche, dans: .en) == "Note")
    #expect(Langue.texte(TextesMateriel.noteDeFiche, dans: .fr) == "Note")
    #expect(Langue.texte("Note", dans: .en) == "Rating")
}
