// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Testing

@testable import CoproFirst

/// Le garde-fou du bogue du 05/11/2026 (#13) : l'onglet « Mes badges » affichait
/// « Cette adresse ne mène pas à une résidence CoproFirst » sur l'iPhone. L'app
/// exigeait un champ `type` que `/acces/mes-vigiks` ne sert pas, et l'API simulée,
/// elle, le fournissait. Les tests étaient donc verts.
///
/// Désormais, l'API simulée d'Accès sert du JSON à la forme EXACTE des routes
/// (`FixturesAcces`), lu par les types générés. Sa confrontation au schéma du serveur
/// (champ non servi, requis absent, énumération, type, à tous les niveaux) est faite
/// par UN juge, `scripts/verifier-fixtures.py` : `verifier-depot.sh` le rejoue contre le
/// contrat du dépôt, la concordance quotidienne (#20) contre la dernière version publiée.

/// Chaque réponse simulée se lit par le type GÉNÉRÉ, comme une vraie réponse.
@Test func lesReponsesSimuleesSeLisentParLesTypesGeneres() throws {
    #expect(try FixturesAcces.lots().count == 3)
    #expect(try FixturesAcces.detenus(.vigik).map(\.type) == ["vigik", "vigik", "vigik", "vigik"])
    #expect(try FixturesAcces.detenus(.telecommande).map(\.type) == ["telecommande", "telecommande"])
    #expect(try FixturesAcces.bauxLus().count == 3)
}

// MARK: - Erreurs : « pas CoproFirst » est réservé à l'entrée

/// Une réponse REÇUE mais illisible dans une résidence ouverte : « inattendue »,
/// jamais « Cette adresse ne mène pas à une résidence CoproFirst ».
@Test func uneReponseIllisibleNEstPasPasCoproFirst() {
    // Ce que le client généré lève quand une réponse n'a pas un champ qu'il exige.
    let erreur = DecodingError.keyNotFound(AnyCodingKey("type"), .init(codingPath: [], debugDescription: "absent"))
    #expect(ErreurService.depuis(erreur) == .inattendue(0))
    #expect(ErreurService.depuis(erreur).phrase != ErreurService.pasCoproFirst.phrase)
}

/// À l'ENTRÉE (GET /config d'une adresse saisie), la même erreur dit « pas CoproFirst ».
@Test func aLEntreeUneReponseIllisibleDitPasCoproFirst() {
    let erreur = DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "HTML"))
    #expect(ErreurService.depuisEntree(erreur) == .pasCoproFirst)
    #expect(ErreurService.depuisEntree(URLError(.notConnectedToInternet)) == .horsLigne)
    #expect(ErreurService.depuisEntree(URLError(.cannotFindHost)) == .injoignable)
    #expect(ErreurService.depuisEntree(ErreurService.hoteInconnu) == .hoteInconnu)
}

private struct AnyCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ texte: String) { stringValue = texte }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

/// Un lot porte le nom SERVI (`nom_du_lot`, `lot_nom`), précédé de son bâtiment s'il en a un — jamais un numéro
/// nu, qui n'est écrit nulle part sur la porte ni la place (#766, coprofirst#3975). « Lot 12 » sans nom servi.
@Test func unLotPorteLeNomServi() throws {
    let json = #"""
        [{"id": 11, "numero": "312", "type": "appartement", "type_appartement": "T3", "batiment_nom": "Bât. 1",
          "nom_du_lot": "Logement 321 (lot 312)"},
         {"id": 12, "numero": "490", "type": "parking", "nom_du_lot": "Place 50 (lot 490)"},
         {"id": 13, "numero": "12", "type": "cave", "batiment_nom": "Bât. 2"}]
        """#
    let lots = try FixturesAcces.lots(json)
    #expect(lots.map(\.intitule) == ["Bât. 1 / Logement 321 (lot 312)", "Place 50 (lot 490)", "Bât. 2 / Lot 12"])
    #expect(lots[0].aCocher == "Bât. 1 / Logement 321 (lot 312)" + Separateur.point + "T3")
    #expect(lots[1].aCocher == lots[1].intitule)
}

/// Le lot loué porte le nom servi avec le bail ; absent, « Lot N ».
@Test func leLotLoueSeNommeAussi() throws {
    #expect(try FixturesHistoriqueDuBail.locationsLues()[0].lot.nomServi == "Logement 21 (lot 15)")
    let tu = FixturesHistoriqueDuBail.mesLocations.replacingOccurrences(
        of: #""lot_nom": "Logement 21 (lot 15)", "#, with: "")
    #expect(tu != FixturesHistoriqueDuBail.mesLocations)
    let servi = try Relecture.generee([Components.Schemas.LocationOut].self, json: tu)
    let premier = try #require(servi.first)
    #expect(Location(premier).lot.nomServi == nil)
}

// MARK: - La note du conseil pour l'occupant, le lot, la date (contrat 3.27.0, coprofirst#3849)

/// Ce que `AccesPorteur` sert au-dessus du plancher se relit dans le corps servi : la note, blancs
/// retirés, et la date de la dernière modification, à l'heure de Paris (23 h 30 UTC le 16, le 17 à
/// Paris) ; servis à `null`, absents (une installation antérieure) ou blancs : aucune note. Le lot,
/// au plancher, se lit par le type généré.
@Test func laNoteEtLaDateSeRelisentAuDessusDuPlancher() throws {
    let vigiks = Dictionary(uniqueKeysWithValues: try FixturesAcces.detenus(.vigik).map { ($0.id, $0) })
    let note = try #require(vigiks[11])
    #expect(note.noteOccupant == "Ouvre aussi le local vélos du Bât. B.")
    #expect(note.lotLibelle == "Logement 21 (lot 15)")
    #expect(FormatsDuSite.dateCourte(note.modifieLe) == "17/12/2026")
    #expect(vigiks[12]?.noteOccupant == nil && vigiks[12]?.modifieLe == nil)  // servis à null
    #expect(vigiks[13]?.noteOccupant == nil && vigiks[13]?.modifieLe == nil)  // non servis
    #expect(vigiks[14]?.noteOccupant == nil)  // que des blancs
    #expect(FormatsDuSite.dateCourte(vigiks[14]?.modifieLe) == "01/09/2025")
    // La personne extérieure, relue dans le MÊME corps, reste lue.
    #expect(vigiks[12]?.personneExterieure?.nom == "Camille EXEMPLE")
    let telecommande = try #require(try FixturesAcces.detenus(.telecommande).first)
    #expect(telecommande.noteOccupant == "Ouvre les deux portails du parking.")
    #expect(telecommande.lotLibelle == "Place 5 & 6 (lot 450)")
}

/// Une date illisible n'éteint qu'elle-même : la note, la personne et le geste de la liste restent
/// lus (la date se relit en texte, puis à la règle de l'app).
@Test func uneDateIllisibleNEteintQuElleMeme() {
    let corps = #"[{"id": 3, "modifie_le": "hier", "note_occupant": "Note", "peut_confier": true}]"#
    let servis = AccesServisAuDessus(corps: Data(corps.utf8))
    #expect(servis.modifieLe(3) == nil)
    #expect(servis.noteOccupant(3) == "Note")
    #expect(servis.peutConfier(3))
}

/// La date telle que le serveur l'écrit (microsecondes, avec ou sans fuseau : UTC) se lit, comme
/// toute date du client généré (`TranscodeurDates`) : elle ne s'éteint pas en production.
@Test(arguments: ["2026-12-16T23:30:00.123456", "2026-12-16T23:30:00.123456+00:00", "2026-12-16T23:30:00"])
func laDateDuServeurSeLitSousSesFormes(_ iso: String) throws {
    let corps = #"[{"id": 3, "modifie_le": "\#(iso)"}]"#
    let date = try #require(AccesServisAuDessus(corps: Data(corps.utf8)).modifieLe(3))
    #expect(FormatsDuSite.dateCourte(date) == "17/12/2026")
}

/// 🔴 Le commentaire du conseil ne se lit jamais dans Mes lots & accès (coprofirst#3701) : il est à
/// lui seul. Servi par erreur, il ne devient ni la note ni rien d'autre de l'accès détenu.
@Test func leCommentaireDuConseilNeSeLitJamaisChezLOccupant() throws {
    let json = #"""
        [{"id": 7, "code": "C0DE0007", "statut": "actif", "chez_locataire": false, "perimetre_cible": [],
          "perimetre_libelle": "", "cree_le": "2025-01-10T09:00:00Z", "commentaire": "Réservé au conseil"}]
        """#
    let generes = try FixturesAcces.lire([Components.Schemas.AccesPorteur].self, json)
    let acces = try #require(AccesDetenu.lus(.vigik, generes, corps: Data(json.utf8)).first)
    #expect(acces.noteOccupant == nil)
    let champs = Mirror(reflecting: acces).children.compactMap(\.label)
    #expect(!champs.contains { $0.localizedCaseInsensitiveContains("commentaire") })
}
