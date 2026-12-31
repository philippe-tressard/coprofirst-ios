// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Le parc que l'API simulée sert à « Badges & télécommandes » — le JSON de
/// `/acces/admin/vigiks` et `/acces/admin/telecommandes`, lu par le type GÉNÉRÉ puis par
/// le MÊME branchement que le service réel, et jugé contre le contrat par
/// `scripts/verifier-fixtures.py`. Les rangs suivent le NOM : « Basile Fictif » (rang 1)
/// passe avant « Alix Exemple » (rang 2) bien que son prénom vienne après (#55). Le rang
/// se lit parmi toutes les personnes connues (contrat 3.10.0, #659) : « Désirée Modèle »,
/// nommée par le fichier des lots, n'a pas de compte et se range par son nom. Sans personne à
/// nommer, le rang suit le dernier, et le nom est celui que le serveur sert (#661) : « — » pour
/// un accès qui a un lot, « En stock » sans lot (`noms_des_porteurs`, coprofirst v3.153.2).
/// Depuis le contrat 3.14.0 (#3702, coprofirst-ios#690, au plancher depuis v3.158.1) : une exception du
/// conseil et son commentaire, et une télécommande d'un prestataire, que `porteur_nom` nomme
/// et que son nom range parmi les personnes. Au-dessus du plancher (contrat 3.18.0, #720) : la
/// télécommande TC-0007, en main d'une personne extérieure — sans porteur, elle reste au lot.
///
/// Tout est inventé : des porteurs qui n'appartiennent à personne.
enum FixturesBadgesCS {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /acces/admin/vigiks → `[AccesAdminOut]`.
    static let vigiks = #"""
        [
          {"id": 1, "code": "4521", "porteur_id": 21, "porteur_nom": "Alix Exemple", "porteur_rang": 2,
           "porteur_cle": "compte:21",
           "lot_id": 12, "lot_libelle": "Logement 12", "perimetre_cible": ["copropriete", "bat_a"],
           "perimetre_libelle": "Bât. A", "statut": "actif", "chez_locataire": false,
           "cree_le": "2026-02-10T09:00:00Z", "exception_cs": true,
           "modifie_le": "2026-12-18T10:30:00Z", "modifie_par_nom": "Céleste Inventé",
           "commentaire": "Ouvre aussi le Bât. B : accès au local vélos, décidé en réunion."},
          {"id": 2, "code": "417D5927", "porteur_id": 22, "porteur_nom": "Basile Fictif", "porteur_rang": 1,
           "porteur_cle": "compte:22",
           "lot_id": 21, "lot_libelle": "Logement 21", "perimetre_cible": ["copropriete", "bat_b"],
           "perimetre_libelle": "Bât. B", "statut": "perdu", "chez_locataire": true,
           "locataire_nom": "Dominique FICTIF", "cree_le": "2026-03-02T09:00:00Z"},
          {"id": 6, "code": "5806", "porteur_id": null, "porteur_nom": "Désirée Modèle", "porteur_rang": 3,
           "porteur_cle": "fichier:modele-desiree",
           "porteur_sans_compte": true, "lot_id": 31, "lot_libelle": "Logement (lot 31)",
           "perimetre_cible": ["copropriete", "bat_a"], "perimetre_libelle": "Bât. A", "statut": "actif",
           "chez_locataire": false, "cree_le": "2026-06-11T09:00:00Z"},
          {"id": 4, "code": "7731", "porteur_id": 23, "porteur_nom": "Céleste Inventé", "porteur_rang": 4,
           "porteur_cle": "compte:23",
           "lot_id": null, "lot_libelle": null, "perimetre_cible": [], "perimetre_libelle": "", "statut": "suspendu",
           "chez_locataire": false, "cree_le": "2025-12-01T09:00:00Z",
           "modifie_le": "2026-11-05T08:00:00Z", "modifie_par_nom": null}
        ]
        """#

    /// GET /acces/admin/telecommandes → `[AccesAdminOut]`.
    static let telecommandes = #"""
        [
          {"id": 3, "code": "TC-0042", "porteur_id": 21, "porteur_nom": "Alix Exemple", "porteur_rang": 2,
           "porteur_cle": "compte:21",
           "lot_id": 104, "lot_libelle": "Place 104", "perimetre_cible": ["parking"],
           "perimetre_libelle": "Parking", "statut": "actif", "chez_locataire": false,
           "cree_le": "2026-04-18T09:00:00Z", "exception_cs": false, "commentaire": null},
          {"id": 9, "code": "TC-0050", "porteur_id": null, "porteur_nom": "Ascenseurs Fictif", "porteur_rang": 0,
           "porteur_cle": "prestataire:4",
           "prestataire_id": 4, "lot_id": null, "lot_libelle": null, "perimetre_cible": ["parking"],
           "perimetre_libelle": "Parking", "statut": "actif", "chez_locataire": false,
           "cree_le": "2026-06-02T09:00:00Z"},
          {"id": 5, "code": "TC-0007", "porteur_id": null, "porteur_nom": "—", "porteur_rang": 5,
           "porteur_cle": "inconnu",
           "lot_id": 105, "lot_libelle": "Place 105", "perimetre_cible": ["parking"],
           "perimetre_libelle": "Parking", "statut": "actif", "chez_locataire": false,
           "cree_le": "2026-05-09T09:00:00Z", "peut_confier": true,
           "personne_exterieure": {"id": 4, "fonction": "Infirmière", "nom": "Camille EXEMPLE",
            "telephone": "01 99 00 00 12", "courriel": null}},
          {"id": 8, "code": "TC-0003", "porteur_id": null, "porteur_nom": "En stock", "porteur_rang": 5,
           "porteur_cle": "stock",
           "lot_id": null, "lot_libelle": null, "perimetre_cible": [], "perimetre_libelle": "",
           "statut": "actif", "chez_locataire": false, "cree_le": "2026-05-09T09:00:00Z"}
        ]
        """#

    /// GET /acces/admin/constats-badges → `[Constat]` : les textes sont ceux du serveur
    /// (`utils/acces_constats`) ; les lots dans `lots`, un accès sans lot dans `objets`
    /// (contrat 3.15.0, #691, au plancher depuis v3.158.1).
    static let ecartsBadges = #"""
        [
          {"code": "badge_lot_sans_proprietaire", "gravite": "avertissement", "lots": ["12", "21"],
          "message": "Badge actif sur un lot qui n'a plus de copropriétaire actif : badge à reprendre ?"},
          {"code": "badge_prestataire_archive", "gravite": "avertissement", "lots": [], "objets": ["badge 7731"],
          "message": "Badge actif d'un prestataire archivé au carnet d'entretien : badge à reprendre ?"}
        ]
        """#

    /// GET /acces/admin/constats-telecommandes → `[Constat]` (contrat 3.14.0, au
    /// plancher depuis v3.158.1) : `utils/acces_constats_telecommandes`.
    static let ecartsTelecommandes = #"""
        [
          {"code": "tc_prestataire_archive", "gravite": "avertissement", "objets": ["télécommande TC-0050"],
          "message": "Télécommande active d'un prestataire archivé au carnet d'entretien : télécommande à reprendre ?"}
        ]
        """#

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "vigiks", schema: "AccesAdminOut", json: vigiks),
        Reponse(nom: "telecommandes", schema: "AccesAdminOut", json: telecommandes),
        Reponse(nom: "homonyme", schema: "AccesAdminOut", json: homonyme),
        Reponse(nom: "ecartsBadges", schema: "Constat", json: ecartsBadges),
        Reponse(nom: "ecartsTelecommandes", schema: "Constat", json: ecartsTelecommandes),
    ]

    /// Les écarts d'un type, lus comme le client généré les lit.
    static func ecartsLus(_ type: TypeAcces) throws -> [ConstatDuLot] {
        let json = type == .vigik ? ecartsBadges : ecartsTelecommandes
        return try Relecture.generee([Components.Schemas.Constat].self, json: json).map(ConstatDuLot.init)
    }

    /// La personne extérieure qui a en main la télécommande TC-0007 (contrat 3.18.0, coprofirst#3777, #720).
    static let auDessus = AuDessusDuPlancher(
        schema: "AccesAdminOut", champs: ["personne_exterieure", "peut_confier"], contrat: "3.18.0")

    /// Le locataire chez qui est le badge 417D5927 (contrat 3.41.0, coprofirst#3957, #758).
    static let locataireAuDessus = AuDessusDuPlancher(
        schema: "AccesAdminOut", champs: ["locataire_nom"], contrat: "3.41.0")

    /// Ce qui réunit les accès d'un porteur (contrat 4.55.0, coprofirst#4424, #937) : opaque, comparable
    /// d'une liste à l'autre — Alix a la même sur son badge et sa télécommande.
    static let porteurAuDessus = AuDessusDuPlancher(
        schema: "AccesAdminOut", champs: ["porteur_cle"], contrat: "4.55.0")

    /// Une SECONDE personne au nom d'Alix, à sa propre clé (#937) : `-badges-homonyme` l'ajoute au parc.
    static let homonyme = #"""
        [
          {"id": 10, "code": "9044", "porteur_id": 24, "porteur_nom": "Alix Exemple", "porteur_rang": 2,
           "porteur_cle": "compte:24", "lot_id": 33, "lot_libelle": "Logement 33",
           "perimetre_cible": ["copropriete"], "perimetre_libelle": "", "statut": "actif",
           "chez_locataire": false, "cree_le": "2026-07-01T09:00:00Z"}
        ]
        """#

    /// Lu comme le client généré le lit, branché comme le service réel.
    static func parcLu() throws -> [AccesDuParc] {
        let avecHomonyme = ProcessInfo.processInfo.arguments.contains("-badges-homonyme")
        return try lu(.vigik, json: vigiks) + (avecHomonyme ? lu(.vigik, json: homonyme) : [])
            + lu(.telecommande, json: telecommandes)
    }

    /// Une liste servie, lue par le type généré puis relue dans son corps (#720).
    static func lu(_ type: TypeAcces, json: String) throws -> [AccesDuParc] {
        let generes = try Relecture.generee([Components.Schemas.AccesAdminOut].self, json: json)
        return AccesDuParc.lus(type, generes, corps: Data(json.utf8))
    }
}
#endif
