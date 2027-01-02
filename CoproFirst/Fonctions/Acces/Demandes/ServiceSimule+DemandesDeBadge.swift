// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les réponses du serveur que l'API simulée sert pour les demandes de badge (coprofirst#4370, #908), en JSON, jugées contre le contrat par `scripts/verifier-fixtures.py`. Tout est inventé, sans aucun nom.
enum FixturesDemandesDeBadge {
    /// GET /acces/commandes/conditions → `ConditionsCommande`, pour un copropriétaire : le prix d'un badge est
    /// réglé, celui d'une télécommande ne l'est pas.
    static let conditions = #"""
        {"prix": [{"type": "vigik", "prix_centimes": 2500}, {"type": "telecommande", "prix_centimes": null}],
         "facture_au_bailleur": false}
        """#

    /// La même route pour un locataire : son bailleur paiera.
    static let conditionsDuLocataire = #"""
        {"prix": [{"type": "vigik", "prix_centimes": 2500}, {"type": "telecommande", "prix_centimes": null}],
         "facture_au_bailleur": true}
        """#

    /// GET /acces/mes-commandes → `[CommandeSuivie]`, les plus récentes d'abord : une demande reçue dont le
    /// conseil fait relire la liste, une en préparation que le conseil a saisie, une remise, une refusée.
    static let mesCommandes = #"""
        [
          {"id": 34, "user_id": 1, "lot_id": 15, "type": "vigik", "quantite": 1,
           "motif": "Je suis présent le soir, après 18 h.", "statut": "en_attente",
           "cree_le": "2026-12-28T09:12:00Z", "raison": "perte", "type_libelle": "Badge Vigik",
           "lot": "Logement 21 (lot 15)", "suivi": "recue", "suivi_libelle": "Reçue", "codes": [],
           "remis_le": null, "remise": "", "motif_refus": null, "a_verifier": true},
          {"id": 31, "user_id": 1, "lot_id": 450, "type": "telecommande", "quantite": 2, "motif": null,
           "statut": "en_attente", "cree_le": "2026-12-20T17:40:00Z", "raison": "supplementaire",
           "type_libelle": "Télécommande parking", "lot": "Place 5 & 6 (lot 450)", "suivi": "en_preparation",
           "suivi_libelle": "En préparation", "codes": ["417D5927", "417D5928"], "remis_le": null,
           "remise": "", "motif_refus": null, "saisie_par_conseil": true, "a_verifier": false},
          {"id": 27, "user_id": 1, "lot_id": 15, "type": "vigik", "quantite": 1, "motif": null,
           "statut": "acceptee", "cree_le": "2026-12-02T08:05:00Z", "raison": "vol",
           "type_libelle": "Badge Vigik", "lot": "Logement 21 (lot 15)", "suivi": "remise",
           "suivi_libelle": "Remis", "codes": ["V-2101"], "remis_le": "2026-12-10",
           "remise": "Dans votre boîte aux lettres le 10 décembre 2026.", "motif_refus": null,
           "a_verifier": false},
          {"id": 19, "user_id": 1, "lot_id": 450, "type": "telecommande", "quantite": 1, "motif": null,
           "statut": "refusee", "cree_le": "2026-11-14T10:30:00Z", "raison": null,
           "type_libelle": "Télécommande parking", "lot": "Place 5 & 6 (lot 450)", "suivi": "refusee",
           "suivi_libelle": "Refusée", "codes": [], "remis_le": null, "remise": "",
           "motif_refus": "Une seule télécommande par place de parking.", "a_verifier": false}
        ]
        """#

    typealias Reponse = ReponseSimulee

    /// Chaque réponse et le schéma de sa route, pour le juge.
    static let parSchema: [Reponse] = [
        Reponse(nom: "conditions", schema: "ConditionsCommande", json: conditions),
        Reponse(nom: "conditionsDuLocataire", schema: "ConditionsCommande", json: conditionsDuLocataire),
        Reponse(nom: "mesCommandes", schema: "CommandeSuivie", json: mesCommandes),
    ]

    // MARK: - Lues comme le service réel les lit

    static func conditionsLues(locataire: Bool) throws -> ConditionsDemande {
        ConditionsDemande(
            try Relecture.generee(
                Components.Schemas.ConditionsCommande.self, json: locataire ? conditionsDuLocataire : conditions))
    }

    static func demandes() throws -> [DemandeSuivie] {
        try Relecture.generee([Components.Schemas.CommandeSuivie].self, json: mesCommandes).map(DemandeSuivie.init)
    }
}

extension ServiceSimule: ServiceDemandesDeBadge {
    func conditionsDeDemande(lot: Int, dans installation: Installation) async throws -> ConditionsDemande {
        try await Task.sleep(for: .milliseconds(200))
        return try FixturesDemandesDeBadge.conditionsLues(locataire: DroitsOnglet(profil: profilSimule).locataire)
    }

    func mesDemandes(_ installation: Installation) async throws -> [DemandeSuivie] {
        try await Task.sleep(for: .milliseconds(200))
        return try modifierSimule(depuis: FixturesDemandesDeBadge.demandes) { $0 }
    }

    func listeVerifiee(_ demande: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(300))
        try modifierSimule(depuis: FixturesDemandesDeBadge.demandes) { demandes in
            // La règle du serveur : sans liste envoyée par le conseil, il n'y a rien à confirmer (409).
            guard let rang = demandes.firstIndex(where: { $0.id == demande && $0.aVerifier }) else {
                throw ErreurService.refus(.init(phrase: "Le conseil ne vous a pas demandé de vérifier vos badges"))
            }
            demandes[rang].aVerifier = false
        }
    }

    /// Ce que le serveur fait d'une demande envoyée : elle entre « Reçue », en tête de « Mes demandes ».
    func recevoirSimulee(_ demande: DemandeAcces, lot: LotDuCompte) throws {
        try modifierSimule(depuis: FixturesDemandesDeBadge.demandes) { demandes in
            let commentaire = demande.motif.trimmingCharacters(in: .whitespacesAndNewlines)
            demandes.insert(
                DemandeSuivie(
                    id: (demandes.map(\.id).max() ?? 0) + 1, type: demande.type.rawValue,
                    typeLibelle: LibellesAcces.typeAcces(demande.type.rawValue), quantite: demande.quantite,
                    lot: lot.intitule, commentaire: commentaire.nulSiVide, creeLe: .now,
                    raison: demande.raison?.rawValue, suivi: "recue", suiviLibelle: "Reçue"),
                at: 0)
        }
    }
}
#endif
