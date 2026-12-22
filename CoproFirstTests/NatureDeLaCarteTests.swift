// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// La nature d'une carte du fil (#78) — lue dans `meta.affaire.natures` de GET /flux par le
/// chemin du service réel (le JSON décodé comme le client généré, puis `ElementDuFil(item:)`).

private func carte(_ type: String, meta: String?) throws -> ElementDuFil {
    let json = #"""
        {"type": "\#(type)", "id": "38", "date": "2026-11-09T09:00:00", "titre": "Ravalement",
         "detail": null, "badges": [], "lien": "/tickets", "meta": \#(meta ?? "null")}
        """#
    return ElementDuFil(item: try Relecture.generee(Components.Schemas.FluxItem.self, json: json))
}

private func natures(_ codes: String) -> String { #"{"ticket_id": 38, "affaire": {"natures": [\#(codes)]}}"# }

@Test func uneAffaireDateeMontreLaNatureCalendrierEnPastilleAvecLaTeinteDuSite() throws {
    let element = try carte("ticket_mis_a_jour", meta: natures(#""calendrier""#))
    let pastille = try #require(element.natureEnPastille)
    // Le libellé et la teinte de la table du site, jamais un mot de l'app.
    #expect(pastille.libelle == "Calendrier")
    #expect(pastille.badge == "badge-purple")
}

@Test func uneActualiteDateeSeClasseActualiteCarLActualitePrime() throws {
    let element = try carte("ticket_ouvert", meta: natures(#""calendrier", "actualite""#))
    #expect(element.natureDeLAffaire?.libelle == "Actualité")
    #expect(element.natureEnPastille?.badge == "badge-blue")
}

@Test func laNatureQueLaRubriqueDitDejaNeSEcritPasDeuxFois() throws {
    // « Affaire » / « Affaire mise à jour » / « Affaire résolue » disent déjà « Affaire ».
    for type in ["ticket_ouvert", "ticket_mis_a_jour", "ticket_resolu"] {
        #expect(try carte(type, meta: natures(#""activite""#)).natureEnPastille == nil, "\(type)")
    }
    // La rubrique « Actualité » dit déjà « Actualité ».
    #expect(try carte("publication", meta: natures(#""actualite", "calendrier""#)).natureEnPastille == nil)
}

@Test func uneRubriqueSansNatureNeMontreAucunePastille() throws {
    #expect(try carte("document", meta: nil).natureEnPastille == nil)
    #expect(try carte("annonce", meta: #"{"annonce_id": 3}"#).natureEnPastille == nil)
    #expect(try carte("sondage_ouvert", meta: #"{"sondage_id": 3}"#).natureEnPastille == nil)
    #expect(try carte("ticket_ouvert", meta: natures("")).natureEnPastille == nil)
}

@Test func uneNatureInconnueRetombeSurLaNatureParDefautDuSite() throws {
    // `natureDe` : `?? NATURES[2]` — « Affaire », que la rubrique ticket dit déjà.
    let element = try carte("ticket_ouvert", meta: natures(#""autre""#))
    #expect(element.natureDeLAffaire?.code == "activite")
}

// MARK: - La gouttière : le pictogramme qui classe la carte (`classeDuFlux`, 11/11/2026)

@Test func uneAffaireMiseAJourMontreLePictogrammeDeSaNatureEtNonLaFlecheDeMiseAJour() throws {
    // « Affaire mise à jour » est déjà écrit sur la carte : la gouttière dit ce qu'est l'affaire.
    #expect(try carte("ticket_mis_a_jour", meta: natures(#""calendrier""#)).pictogramme == "calendar-days")
    #expect(try carte("ticket_mis_a_jour", meta: natures(#""activite""#)).pictogramme == "wrench")
    #expect(try carte("ticket_resolu", meta: natures(#""actualite""#)).pictogramme == "newspaper")
}

@Test func uneRubriqueSansNatureGardeLePictogrammeDeSaRubrique() throws {
    #expect(try carte("document", meta: nil).pictogramme == "file-text")
    // Une installation qui ne sert pas encore les natures : la rubrique, comme le site.
    #expect(try carte("ticket_mis_a_jour", meta: nil).pictogramme == "refresh-cw")
}

@Test func chaquePictogrammeDeLaGouttiereEstUnTraceDuSiteEmbarque() {
    // Le tracé Lucide généré (`Pictogrammes.xcassets`), jamais le repli SF Symbols.
    let noms = Set(NaturesDuFil.parType.values.map(\.icone)).union(TablesAffaires.natures.map(\.icone))
    for nom in noms.sorted() {
        #expect(PictogrammeDuSite.image(nom) != nil, "\(nom) : pas de tracé embarqué")
    }
}

// MARK: - La carte d'un Bug s'efface au Fil (`meta.affaire.discret`, #733, coprofirst#3848)

private func discret(
    _ valeur: String?, type: String = "ticket_ouvert", registre: String? = nil
) throws -> ElementDuFil {
    let servi = valeur.map { #", "discret": \#($0)"# } ?? ""
    let meta = #"{"ticket_id": 38, "affaire": {"natures": ["activite"]\#(servi)}}"#
    let json = #"""
        {"type": "\#(type)", "id": "38", "date": "2026-11-09T09:00:00", "titre": "Le plan ne charge pas",
         "detail": null, "badges": [], "meta": \#(meta)\#(registre.map { #", "registre": "\#($0)""# } ?? "")}
        """#
    return ElementDuFil(item: try Relecture.generee(Components.Schemas.FluxItem.self, json: json))
}

/// Le serveur décide (`nature_affaire.discret_au_fil`) : l'app LIT le champ, ne redérive jamais la
/// catégorie. Absent — une installation plus ancienne —, la carte reste pleine.
@Test func leChampDiscretSeLitSansRededuireLaCategorie() throws {
    #expect(try discret("true").affaireDiscrete)
    #expect(try !discret("false").affaireDiscrete)
    #expect(try !discret(nil).affaireDiscrete, "absent : pleine")
    #expect(try !discret("null").affaireDiscrete)
    // Hors de `meta.affaire`, rien : un `discret` d'ailleurs ne vaut pas celui de l'affaire.
    let ailleurs = #"{"ticket_id": 38, "discret": true, "affaire": {"natures": ["activite"]}}"#
    var element = try discret(nil)
    element.poser(MetaDuFil(json: ailleurs))
    #expect(!element.affaireDiscrete)
}

@Test func uneCarteDiscreteSEffaceEtSeClasseBugEnPictogrammeEtEnLibelle() throws {
    let element = try discret("true")
    #expect(element.effacee)
    #expect(element.pictogramme == "bug")
    #expect(element.classementBug == "Bug")
    // La carte pleine garde sa rubrique et le pictogramme de sa nature.
    let pleine = try discret("false")
    #expect(!pleine.effacee)
    #expect(pleine.pictogramme == "wrench")
    #expect(pleine.classementBug == nil)
}

/// Le classement « Bug » prend la place de la NATURE, pas celle de l'événement : « Dossier résolu »
/// et « Dossier mis à jour » restent dits, avec leur pictogramme remplacé par le tracé du Bug.
@Test func leBugRemplaceLaNatureEtLaisseLaRubriqueDeLEvenement() throws {
    for (type, libelle) in [("ticket_resolu", "Dossier résolu"), ("ticket_mis_a_jour", "Dossier mis à jour")] {
        let element = try discret("true", type: type)
        #expect(element.effacee && element.classementBug == "Bug", "\(type)")
        #expect(element.nature.libelle == libelle, "\(type)")
        #expect(element.pictogramme == "bug", "\(type)")
    }
}

/// L'urgence ne s'efface jamais : une carte urgente garde « Urgent » et son liseré, même servie discrète.
@Test func uneUrgenceNeSEffacePas() throws {
    #expect(try !discret("true", registre: "urgent").effacee)
    #expect(try discret("true", registre: "urgent").classementBug == nil)
    var urgente = try discret("true")
    urgente.poser(MetaDuFil(json: #"{"affaire": {"discret": true, "urgente": true}}"#))
    #expect(urgente.lisereRouge && !urgente.effacee)
}

/// « Bug » s'écrit pareil dans les deux langues (abrégé identique, coprofirst#3848).
@Test func leLibelleBugEstLeMemeEnFrancaisEtEnAnglais() {
    #expect(Langue.texte("Bug", dans: .fr) == "Bug")
    #expect(Langue.texte("Bug", dans: .en) == "Bug")
}

/// Le tracé du Bug est celui du site, embarqué — jamais le repli SF Symbols.
@Test func leTraceDuBugEstEmbarque() {
    #expect(PictogrammeDuSite.image(ElementDuFil.pictogrammeBug) != nil)
}
