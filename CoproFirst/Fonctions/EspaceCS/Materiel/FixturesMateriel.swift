// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les clés et le matériel que l'API simulée sert — le JSON de `GET /materiel`, de ses Archives
/// et d'un historique, lu par le type GÉNÉRÉ puis par le MÊME branchement que le service réel
/// (`ObjetCommun(_:)`), et jugé contre le contrat par `scripts/verifier-fixtures.py`.
///
/// De quoi voir chaque état : une clé à sa place que la tournée réclame (C-01), un trousseau
/// dont un exemplaire est en main du lecteur et un autre en retard chez une entreprise (C-02),
/// un matériel en panne (M-01), un autre en garde permanente chez une personne sans compte
/// (M-02). Tout est inventé : aucun nom de personne réelle.
enum FixturesMateriel {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /materiel → `[ObjetRead]`.
    static let objets = #"""
        [
          {"id": 1, "nature": "cle", "repere": "C-01", "libelle": "Toit du bâtiment A", "quantite": 1,
           "perdus": 0, "disponibles": 1, "etat": "disponible", "a_verifier": true,
           "perimetre_cible": ["bat_a"], "ouvre_libelle": "Bât. A", "en_panne": false, "archivee": false,
           "rangement": "Boîte à clés du local vélos, crochet 1", "note": "Ne pas la prêter sans prévenir le syndic.",
           "rangement_perimetre": ["bat_a"], "rangement_lieu": "Bât. A",
           "photos_urls": [], "vu_le": "2025-11-03T09:00:00Z", "vu_par_nom": "Camille EXEMPLE",
           "cree_le": "2025-06-12T08:30:00Z", "sorties": []},
          {"id": 2, "nature": "cle", "repere": "C-02", "libelle": "Local technique", "quantite": 3,
           "perdus": 0, "disponibles": 1, "etat": "disponible", "a_verifier": false,
           "perimetre_cible": [], "ouvre_libelle": "", "en_panne": false, "archivee": false,
           "rangement": "Boîte à clés du local vélos, crochet 2", "photos_urls": [],
           "vu_le": "2026-12-01T10:00:00Z", "vu_par_nom": "Lucie EXEMPLE", "cree_le": "2025-06-12T08:35:00Z",
           "sorties": [
             {"id": 21, "genre": "prestataire", "nom": "Ascenseurs Démo", "telephone": "01 99 00 12 34",
              "moi": false, "pris_le": "2026-11-18T08:00:00Z", "retour_prevu": "2026-11-25", "en_retard": true,
              "perdu": false, "saisi_par_nom": "Lucie EXEMPLE"},
             {"id": 22, "genre": "compte", "nom": "Camille EXEMPLE", "moi": true,
              "pris_le": "2026-12-28T17:20:00Z", "retour_prevu": "2027-01-04", "en_retard": false,
              "perdu": false, "saisi_par_nom": "Camille EXEMPLE"}]},
          {"id": 3, "nature": "materiel", "repere": "M-01", "libelle": "Tondeuse", "quantite": 1,
           "perdus": 0, "disponibles": 1, "etat": "en_panne", "a_verifier": false, "perimetre_cible": [],
           "ouvre_libelle": "", "en_panne": true, "archivee": false, "rangement": "Local jardin, à gauche",
           "photos_urls": ["/uploads/tondeuse.jpg"], "cree_le": "2026-03-02T14:00:00Z", "sorties": [],
           "derniere": {"id": 30, "genre": "compte", "nom": "Marc DÉMO", "moi": false,
                        "pris_le": "2026-10-03T09:00:00Z", "rendu_le": "2026-10-03T12:10:00Z", "perdu": false}},
          {"id": 4, "nature": "materiel", "repere": "M-02", "libelle": "Échelle 3 m", "quantite": 1,
           "perdus": 0, "disponibles": 0, "etat": "sorti", "a_verifier": false, "perimetre_cible": [],
           "ouvre_libelle": "", "en_panne": false, "archivee": false, "rangement": "Local jardin, au mur",
           "photos_urls": [], "cree_le": "2026-03-02T14:05:00Z",
           "sorties": [
             {"id": 41, "genre": "exterieur", "nom": "Sacha Témoin", "fonction": "Jardinier",
              "telephone": "06 39 98 00 41", "courriel": "sacha.temoin@example.com", "moi": false,
              "pris_le": "2026-09-01T07:30:00Z", "en_retard": false, "perdu": false,
              "saisi_par_nom": "Camille EXEMPLE"}]}
        ]
        """#

    /// GET /materiel/archives → `[ObjetRead]`.
    static let archives = #"""
        [
          {"id": 9, "nature": "cle", "repere": "C-09", "libelle": "Ancienne loge", "quantite": 1,
           "perdus": 0, "disponibles": 1, "etat": "disponible", "a_verifier": true, "perimetre_cible": [],
           "ouvre_libelle": "", "en_panne": false, "archivee": true, "rangement": "Armoire du conseil",
           "photos_urls": [], "cree_le": "2024-02-10T10:00:00Z", "sorties": []}
        ]
        """#

    /// GET /materiel/2/historique → `[DetentionRead]`, les quatre cas de « Qui l'a eu » (#935) : rendu par un
    /// autre, perdu et noté par un autre, rendu par l'emprunteur, perdu par un compte qui n'existe plus.
    static let historique = #"""
        [
          {"id": 26, "genre": "exterieur", "nom": "Sacha Témoin", "fonction": "Jardinier", "moi": false,
           "pris_le": "2026-12-30T10:05:00Z", "rendu_le": "2026-12-31T08:12:00Z", "perdu": false,
           "rendu_par_nom": "Camille EXEMPLE"},
          {"id": 25, "genre": "compte", "nom": "Marc Témoin", "moi": false, "pris_le": "2026-11-03T08:30:00Z",
           "rendu_le": "2026-11-20T17:45:00Z", "perdu": true, "rendu_par_nom": "Camille EXEMPLE"},
          {"id": 20, "genre": "compte", "nom": "Lucie EXEMPLE", "moi": false, "pris_le": "2026-10-11T09:00:00Z",
           "rendu_le": "2026-10-12T18:00:00Z", "perdu": false, "rendu_par_nom": "Lucie EXEMPLE"},
          {"id": 19, "genre": "inconnu", "nom": "Personne effacée", "moi": false,
           "pris_le": "2026-02-01T09:00:00Z", "rendu_le": "2026-02-20T09:00:00Z", "perdu": true}
        ]
        """#

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "objets", schema: "ObjetRead", json: objets),
        Reponse(nom: "archives", schema: "ObjetRead", json: archives),
        Reponse(nom: "historique", schema: "DetentionRead", json: historique),
    ]

    /// Le périmètre du rangement et son lieu en clair (contrat 4.56.0, coprofirst#4435, #934), relus du corps
    /// servi par `RangementsServis` : `ObjetRead` est greffé à la v4.79.0, qui ne les sert pas.
    static let auDessus = AuDessusDuPlancher(
        schema: "ObjetRead", champs: ["rangement_lieu", "rangement_perimetre"], contrat: "4.56.0")

    /// `-materiel-type-inconnu` : le faux serveur range aussi une fiche d'un type que le contrat du
    /// client ne nomme pas, comme un serveur plus récent en sert (#927). Construite ici, pas en
    /// JSON : le juge des fixtures la refuserait, à raison, tant que le contrat ne la sert pas.
    static var typeInconnu: [ObjetCommun] {
        guard ProcessInfo.processInfo.arguments.contains("-materiel-type-inconnu") else { return [] }
        return [
            ObjetCommun(
                id: 5, nature: "consommable", repere: "S-01", libelle: "Ampoules E27", quantite: 150,
                disponibles: 150, rangement: "Armoire du conseil, étagère du bas",
                creeLe: Date(timeIntervalSince1970: 1_798_000_000)),
        ]
    }

    /// Une liste servie, branchée comme le service réel : le type généré, puis ce que le corps dit du rangement.
    private static func fiches(_ json: String) throws -> [ObjetCommun] {
        let servi = RangementsServis(corps: Data(json.utf8))
        return try Relecture.generee([Components.Schemas.ObjetRead].self, json: json).map {
            ObjetCommun($0, servi: servi)
        }
    }

    /// Lues comme le client généré les lit, branchées comme le service réel.
    static func lus() throws -> MaterielSimule {
        MaterielSimule(
            objets: try fiches(objets) + fiches(archives) + typeInconnu,
            historiques: [
                2: try Relecture.generee([Components.Schemas.DetentionRead].self, json: historique)
                    .map(Detention.init),
            ])
    }
}
#endif
