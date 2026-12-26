// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce que l'API simulée sert des lots rendus ou retirés (#820, contrat 4.18.0) : du JSON à la forme des routes, lu
/// par les types générés puis par le MÊME branchement que le service réel, confronté au schéma par
/// `scripts/verifier-fixtures.py`. Tout est inventé.
enum FixturesRetourDeLot {
    typealias Reponse = ReponseSimulee

    /// GET /bailleur/mes-lots-a-rendre → `[LotARendre]` (`-compte locataire`) : le logement ne se rend pas, les lots
    /// en plus si — dont la place 460, qu'il loue sans bail.
    static let aRendre = #"""
        [
          {"lot_id": 15, "bail_id": 3, "peut_rendre": false,
        "refus": "C'est votre seul logement : pour votre départ, voyez avec votre propriétaire ou le conseil syndical"},
          {"lot_id": 450, "bail_id": 7, "peut_rendre": true, "refus": null},
          {"lot_id": 417, "bail_id": 8, "peut_rendre": true, "refus": null},
          {"lot_id": 460, "bail_id": null, "peut_rendre": true, "refus": null}
        ]
        """#

    /// GET /lots/mes-lots → `[LotRead]` : ce que le locataire y a de plus à ce contrat, la place louée sans bail.
    static let loueSansBail = #"""
        [
          {"id": 460, "numero": "460", "type": "parking", "etage": -2, "batiment_nom": "Bât. B",
           "type_lien": "locataire", "numero_usage": "12", "libelle_type": "Parking",
           "libelle_type_complet": "Parking", "libelle_nature": "Parking", "nom_du_lot": "Place 12 (lot 460)",
           "etage_libelle": "SS 2", "alertes": [], "perimetres": []}
        ]
        """#

    /// GET /bailleur/locataires-sans-bail → `[LocataireSansBail]` (`-compte bailleur`).
    static let sansBail = #"""
        [
          {"lot_id": 417, "lot_nom": "Local à vélos (lot 417)", "locataire_id": 82,
           "locataire_nom_affiche": "Locataire DU LOT 417"}
        ]
        """#

    /// GET /bailleur/lots-rendus et …-du-conseil → `[LotSansBailOut]` : un lot rendu avec son motif et un mot.
    static let rendus = #"""
        [
          {"cle": "450:83", "lot_id": 450, "lot_nom": "Place 5 & 6 (lot 450)", "locataire": "Locataire DU LOT 450",
           "le": "2026-12-20T17:40:00Z",
           "historique": [
             {"texte": "Lot rendu par le locataire", "precisions": ["Motif : lot jamais remis au locataire"],
              "commentaire": "Je n'ai jamais reçu les clés de cette place.", "auteur": "Locataire DU LOT 450",
              "le": "2026-12-20T17:40:00Z"}
           ]}
        ]
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "lotsARendre", schema: "LotARendre", json: aRendre),
        Reponse(nom: "lotLoueSansBail", schema: "LotRead", json: loueSansBail),
        Reponse(nom: "locatairesSansBail", schema: "LocataireSansBail", json: sansBail),
        Reponse(nom: "lotsRendus", schema: "LotSansBailOut", json: rendus),
    ]

    static func aRendreLus() throws -> [LotARendre] {
        try Relecture.generee([Components.Schemas.LotARendre].self, json: aRendre).map(LotARendre.init)
    }

    static func sansBailLus() throws -> [LocataireSansBail] {
        try Relecture.generee([Components.Schemas.LocataireSansBail].self, json: sansBail)
            .map(LocataireSansBail.init)
    }

    static func rendusLus() throws -> [LotRendu] {
        try Relecture.generee([Components.Schemas.LotSansBailOut].self, json: rendus).map(LotRendu.init)
    }
}

/// Ce que les gestes simulés ont changé : comme sur le serveur, un lot rendu quitte ses listes, et son mot entre dans
/// l'historique de son bail — sans bail, dans les lots rendus.
struct RetoursSimules {
    var rendus: Set<Int> = []
    /// Par bail, du plus récent au plus ancien, lus par ses trois lecteurs.
    var gestes: [Int: [GesteDuBail]] = [:]
    /// Ceux du bailleur et du conseil, puis ceux du locataire.
    var lotsDuBailleur: [LotRendu]
    var lotsDuLocataire: [LotRendu] = []
    var sansBail: [LocataireSansBail]
    var aRendre: [LotARendre]

    init() throws {
        lotsDuBailleur = try FixturesRetourDeLot.rendusLus()
        sansBail = try FixturesRetourDeLot.sansBailLus()
        aRendre = try FixturesRetourDeLot.aRendreLus()
    }

    /// Un mot d'aujourd'hui, borné comme le contrat le borne (422).
    static func geste(_ texte: String, _ commentaire: String?, motif: String? = nil) throws -> GesteDuBail {
        if let commentaire, commentaire.unicodeScalars.count > LimitesDuCommentaire.caracteres {
            throw ErreurService.inattendue(422)
        }
        return GesteDuBail(
            texte: texte, commentaire: commentaire, precisions: motif.map { [$0] } ?? [],
            auteur: "Camille EXEMPLE", le: .now)
    }
}

extension ServiceSimule: ServiceRetourDeLot {
    /// Les baux dont le lot est rendu, et ce que ses gestes ont ajouté à leur historique : lus par `mesLocations`,
    /// `mesLots` et `historiqueDuBail`.
    var retours: RetoursSimules { get throws { try modifierSimule(depuis: RetoursSimules.init) { $0 } } }

    func lotsARendre(_ installation: Installation) async throws -> [LotARendre] {
        try await repondreAuRetour(installation)
        guard DroitsOnglet(profil: profilSimule).locataire else { return [] }
        return try retours.aRendre
    }

    func rendre(lot: Int, motif: MotifDuRetour, commentaire: String?, dans installation: Installation) async throws {
        try await repondreAuRetour(installation)
        let loues = try FixturesAcces.lots(FixturesRetourDeLot.loueSansBail)
        let bail = try FixturesHistoriqueDuBail.locationsLues().first { $0.lot.id == lot && $0.bail.enCours }?.id
        try modifierSimule(depuis: RetoursSimules.init) { retours in
            guard let servi = retours.aRendre.first(where: { $0.lot == lot }) else {
                throw ErreurService.depuisLecture(404)
            }
            if let refus = servi.refus { throw ErreurService.refus(.init(phrase: refus)) }
            let pourquoi = motif == .rendu ? "Motif : lot rendu au bailleur" : "Motif : lot jamais remis au locataire"
            let geste = try RetoursSimules.geste("Lot rendu par le locataire", commentaire, motif: pourquoi)
            retours.aRendre.removeAll { $0.lot == lot }
            retours.rendus.insert(lot)
            if let bail {
                retours.gestes[bail, default: []].insert(geste, at: 0)
            } else if let rendu = loues.first(where: { $0.id == lot }) {
                retours.lotsDuLocataire.insert(
                    LotRendu(cle: "\(lot):moi", lot: rendu.intitule, historique: [geste]), at: 0)
            }
        }
    }

    func locatairesSansBail(_ installation: Installation) async throws -> [LocataireSansBail] {
        try await repondreAuRetour(installation)
        return try retours.sansBail
    }

    func retirer(_ locataire: LocataireSansBail, commentaire: String?, dans installation: Installation) async throws {
        try await repondreAuRetour(installation)
        try modifierSimule(depuis: RetoursSimules.init) { retours in
            guard retours.sansBail.contains(locataire) else {
                throw ErreurService.refus(.init(phrase: "Locataire introuvable"))
            }
            let geste = try RetoursSimules.geste("Lot retiré au locataire", commentaire)
            retours.sansBail.removeAll { $0 == locataire }
            retours.lotsDuBailleur.insert(
                LotRendu(
                    cle: "\(locataire.lot):\(locataire.id)", lot: locataire.lotNom, locataire: locataire.nom,
                    historique: [geste]), at: 0)
        }
    }

    func commenter(bail: Int, _ commentaire: String, par lecteur: LecteurDesBaux, dans installation: Installation)
        async throws {
        try await repondreAuRetour(installation)
        guard !commentaire.isEmpty else { throw ErreurService.inattendue(422) }
        try modifierSimule(depuis: RetoursSimules.init) { retours in
            retours.gestes[bail, default: []].insert(
                try RetoursSimules.geste("Commentaire", commentaire), at: 0)
        }
    }

    func lotsRendus(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws -> [LotRendu] {
        try await repondreAuRetour(installation)
        return try lecteur == .locataire ? retours.lotsDuLocataire : retours.lotsDuBailleur
    }

    private func repondreAuRetour(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        guard installation.sert(.retourDeLot) else { throw ErreurService.depuisLecture(404) }
    }
}
#endif
