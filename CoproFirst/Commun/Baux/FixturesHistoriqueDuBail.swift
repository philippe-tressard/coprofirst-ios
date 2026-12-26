// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Ce que l'API simulée sert de l'historique d'un bail (#767, contrat 4.5.0) : du JSON à la forme des routes, lu
/// par les types générés puis par le MÊME branchement que le service réel, confronté au schéma par
/// `scripts/verifier-fixtures.py`. Tout est inventé.
enum FixturesHistoriqueDuBail {
    typealias Reponse = ReponseSimulee

    /// GET /bailleur/baux/3/historique → `[GesteBailOut]`, du plus récent au plus ancien : la correction dit
    /// l'avant et l'après, la fin d'un rattachement n'a pas d'auteur.
    static let gestes = #"""
        [
          {"texte": "Bail corrigé", "precisions": ["Date d'entrée : 01/08/2025 → 01/09/2025", "Notes"],
           "auteur": "Camille EXEMPLE", "le": "2026-12-02T10:15:00Z"},
          {"texte": "Vigik A4F21C09 : remis au locataire", "precisions": [], "auteur": "Camille EXEMPLE",
           "le": "2025-09-01T10:00:00Z"},
          {"texte": "Clé de la porte palière : remis au locataire", "precisions": ["Quantité : 2"],
           "auteur": "Camille EXEMPLE", "le": "2025-09-01T09:55:00Z"},
          {"texte": "Compte du locataire rattaché au bail", "auteur": null, "le": "2025-08-25T08:00:00Z"},
          {"texte": "Bail enregistré", "precisions": ["Date d'entrée : 01/08/2025"], "auteur": "Camille EXEMPLE",
           "le": "2025-08-20T10:00:00Z"}
        ]
        """#

    /// GET /bailleur/mes-locations/3/historique → `[GesteBailOut]` : le serveur tait au locataire les notes.
    static let gestesDuLocataire = #"""
        [
          {"texte": "Bail corrigé", "precisions": ["Date d'entrée : 01/08/2025 → 01/09/2025"],
           "auteur": "Camille EXEMPLE", "le": "2026-12-02T10:15:00Z"},
          {"texte": "Vigik A4F21C09 : remis au locataire", "precisions": [], "auteur": "Camille EXEMPLE",
           "le": "2025-09-01T10:00:00Z"}
        ]
        """#

    /// GET /bailleur/baux-supprimes et …-du-conseil → `[BailSupprimeOut]`.
    static let supprimes = #"""
        [
          {"bail_id": 1, "lot_nom": "Bât. B / Logement (lot 31)", "supprime_le": "2026-11-20T09:30:00Z",
           "historique": [
             {"texte": "Bail supprimé", "precisions": [], "auteur": "Camille EXEMPLE", "le": "2026-11-20T09:30:00Z"},
             {"texte": "Bail enregistré", "precisions": ["Date d'entrée : 01/11/2026"], "auteur": "Camille EXEMPLE",
              "le": "2026-11-02T14:00:00Z"}
           ]}
        ]
        """#

    /// GET /bailleur/mes-locations → `[LocationOut]` (`-compte locataire`) : deux lots du même propriétaire, un
    /// troisième d'un propriétaire sans compte (clé et nom vides), et un bail terminé.
    static let mesLocations = #"""
        [
          {"id": 3, "lot_id": 15, "statut": "actif", "lot_batiment_nom": "Bât. A", "lot_numero": "15",
           "lot_nom": "Logement 21 (lot 15)", "lot_type": "appartement", "lot_type_appartement": "T3", "lot_etage": 2,
           "lot_etage_libelle": "2ème", "lot_libelle_type_complet": "Appartement – T3", "lot_superficie": 64.5,
           "date_entree": "2025-09-01", "date_entree_connue": true, "date_sortie_prevue": null,
           "date_sortie_reelle": null, "bailleur_cle": "compte:70", "bailleur_prenom": "Sacha",
           "bailleur_nom": "Exemple", "bailleur_nom_affiche": "Sacha EXEMPLE", "bailleur_email": "bailleur@example.com",
           "bailleur_telephone": "01 99 00 00 70",
           "acces": [
             {"id": 14, "code": "A4F21C09", "type": "vigik", "lot_id": 15, "lot_label": "Logement 21 (lot 15)",
              "lot_type": "appartement", "lot_libelle_type": "Appartement – T3", "statut": "actif",
              "chez_locataire": true, "bail_id": 3, "cree_le": "2025-01-10T09:00:00Z"}
           ],
           "objets": [
             {"id": 1, "bail_id": 3, "type": "cle", "libelle": "Clé de la porte palière", "quantite": 2,
              "reference": null, "statut": "en_possession", "remis_le": "2025-09-01", "rendu_le": null,
              "cree_le": "2025-09-01T10:00:00Z"}
           ]},
          {"id": 7, "lot_id": 450, "statut": "en_cours_sortie", "lot_batiment_nom": "Bât. B", "lot_numero": "450",
           "lot_nom": "Place 5 & 6 (lot 450)", "lot_type": "parking", "lot_type_appartement": null, "lot_etage": -2,
           "lot_etage_libelle": "SS 2", "lot_libelle_type_complet": "Parking", "lot_superficie": null,
           "date_entree": "2026-12-01", "date_entree_connue": false, "date_sortie_prevue": "2027-01-31",
           "date_sortie_reelle": null, "bailleur_cle": "compte:70", "bailleur_prenom": "Sacha",
           "bailleur_nom": "Exemple", "bailleur_nom_affiche": "Sacha EXEMPLE", "bailleur_email": "bailleur@example.com",
           "bailleur_telephone": "01 99 00 00 70", "acces": [], "objets": []},
          {"id": 8, "lot_id": 417, "statut": "actif", "lot_batiment_nom": "Bât. A", "lot_numero": "417",
           "lot_nom": "Local à vélos (lot 417)", "lot_type": "cave", "lot_type_appartement": null, "lot_etage": -1,
           "lot_etage_libelle": "SS 1", "lot_libelle_type_complet": "Cave", "lot_superficie": 4,
           "date_entree": "2026-10-01", "date_entree_connue": true, "date_sortie_prevue": null,
           "date_sortie_reelle": null, "bailleur_cle": "", "bailleur_prenom": "", "bailleur_nom": "",
           "bailleur_nom_affiche": "", "bailleur_email": null, "bailleur_telephone": null, "acces": [], "objets": []},
          {"id": 2, "lot_id": 31, "statut": "termine", "lot_batiment_nom": "Bât. B", "lot_numero": "31",
           "lot_nom": "Logement (lot 31)", "lot_type": "appartement", "lot_type_appartement": "T2", "lot_etage": 3,
           "lot_etage_libelle": "3ème", "lot_libelle_type_complet": "Appartement – T2", "lot_superficie": 41,
           "date_entree": "2021-03-01", "date_entree_connue": true, "date_sortie_prevue": "2025-06-30",
           "date_sortie_reelle": "2025-07-02", "bailleur_cle": "compte:71", "bailleur_prenom": "Camille",
           "bailleur_nom": "Exemple", "bailleur_nom_affiche": "Camille EXEMPLE", "bailleur_email": null,
           "bailleur_telephone": null, "acces": [], "objets": []}
        ]
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "gestesDuBail", schema: "GesteBailOut", json: gestes),
        Reponse(nom: "gestesDuBailAuLocataire", schema: "GesteBailOut", json: gestesDuLocataire),
        Reponse(nom: "bauxSupprimes", schema: "BailSupprimeOut", json: supprimes),
        Reponse(nom: "mesLocations", schema: "LocationOut", json: mesLocations),
    ]

    static func lus(_ json: String) throws -> [GesteDuBail] {
        try Relecture.generee([Components.Schemas.GesteBailOut].self, json: json).map(GesteDuBail.init)
    }

    static func supprimesLus() throws -> [BailSupprime] {
        try Relecture.generee([Components.Schemas.BailSupprimeOut].self, json: supprimes).map(BailSupprime.init)
    }

    static func locationsLues() throws -> [Location] {
        try Relecture.generee([Components.Schemas.LocationOut].self, json: mesLocations).map(Location.init)
    }
}

extension Location {
    /// Le bail d'un lot que son locataire a rendu (#820) : terminé, ses badges revenus au bailleur.
    fileprivate var rendue: Location {
        var fini = bail
        fini.statut = "termine"
        return Location(bail: fini, lot: lot, proprietaire: proprietaire, cleProprietaire: cleProprietaire, badges: [])
    }
}

extension ServiceSimule: ServiceHistoriqueDuBail {
    /// Les badges qu'on déplace s'écrivent en tête de l'historique du bail, comme le serveur les y fond : au conseil,
    /// le bail 5 n'a que ses remises — aucune tant que rien n'a bougé ; au bailleur, elles précèdent ses gestes (#770).
    func historiqueDuBail(_ bail: Int, vuPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [GesteDuBail] {
        try await repondreAuHistorique(installation)
        // Les commentaires et le retour du lot (#820) sont les plus récents.
        return try (retours.gestes[bail] ?? []) + gestesServis(bail, vuPar: lecteur)
    }

    private func gestesServis(_ bail: Int, vuPar lecteur: LecteurDesBaux) throws -> [GesteDuBail] {
        switch (lecteur, bail) {
        case (.conseil, 5): return try remises(bail)
        case (.bailleur, _):
            return try remises(bail) + FixturesHistoriqueDuBail.lus(FixturesHistoriqueDuBail.gestes)
        case (.locataire, 3): return try FixturesHistoriqueDuBail.lus(FixturesHistoriqueDuBail.gestesDuLocataire)
        case (.locataire, _): return []
        default: return try FixturesHistoriqueDuBail.lus(FixturesHistoriqueDuBail.gestes)
        }
    }

    private func remises(_ bail: Int) throws -> [GesteDuBail] {
        try BadgesSimules.partage.historique(bail: bail).map { remise in
            let type = remise.type == "vigik" ? "Vigik" : "Télécommande"
            let fait = remise.geste == "remis" ? "remis au locataire" : "rendu"
            return GesteDuBail(texte: "\(type) \(remise.code) : \(fait)", auteur: remise.auteur, le: remise.le)
        }
    }

    func bauxSupprimes(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [BailSupprime] {
        try await repondreAuHistorique(installation)
        return lecteur == .locataire ? [] : try FixturesHistoriqueDuBail.supprimesLus()
    }

    func mesLocations(_ installation: Installation) async throws -> [Location] {
        try await repondreAuHistorique(installation)
        guard DroitsOnglet(profil: profilSimule).locataire else { return [] }
        let rendus = try retours.rendus
        return try FixturesHistoriqueDuBail.locationsLues().map { rendus.contains($0.lot.id) ? $0.rendue : $0 }
    }

    private func repondreAuHistorique(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        guard installation.sert(.historiqueDuBail) else { throw ErreurService.depuisLecture(404) }
    }
}
#endif
