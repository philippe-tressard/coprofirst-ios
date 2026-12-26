// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les affaires que l'API simulée sert à leur fiche — en JSON, tel que GET /tickets/{id}
/// et GET /tickets/{id}/evolutions les renvoient, lues par les types GÉNÉRÉS puis par le
/// MÊME branchement que le service réel (`DetailAffaire.lue`), et jugées contre le
/// contrat par `scripts/verifier-fixtures.py`.
///
/// Les droits sont ceux d'un RÉSIDENT, à la forme du serveur v3.88.1 : l'auteur de
/// l'affaire 41, engagée chez le syndic, garde le crayon (`peut_corriger`) sans plus
/// corriger le contenu (`peut_modifier`, #127). Le conseil syndical reçoit les siens de
/// `ServiceSimule.affaires(_:conseil:)`. Tout est inventé : aucun nom de personne.
enum FixturesDetailAffaire {
    typealias Reponse = FixturesAcces.Reponse

    // swiftlint:disable line_length
    /// GET /tickets/{id} → `TicketRead`, une affaire par identifiant. Une chaîne JSON ne
    /// passe pas à la ligne : la description mise en forme de l'affaire 41 (gras, liste,
    /// lien — ce que `TexteRiche` rend) tient sur une seule.
    static let affaires = #"""
        [
          {"id": 41, "numero": "A-0041", "titre": "Fuite d'eau au plafond du parking",
           "description": "<p>Une infiltration goutte au niveau -1, place 12. Le sol est <strong>glissant</strong>&nbsp;: un seau a été posé en attendant le plombier.</p><ol><li><p>Merci de contourner la zone, et de ne pas déplacer le seau posé sous la fuite ;</p></li><li><p>photos jointes ci-dessous.</p></li></ol><p>Le contrat d'entretien : <a href=\"https://www.example.org/contrat\">consulter</a>.</p>",
           "categorie": "sinistre", "categorie_libelle": "Sinistre", "statut": "en_cours", "a_la_main": "Syndic", "prestataires_en_main": "",
           "statut_libelle": "Chez le syndic", "priorite": "haute", "urgente": true, "close": false,
           "epingle": true, "nombre_suites": 3,
           "colonne_kanban": "syndic", "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-09T09:00:00Z", "auteur_nom": "Un résident du bâtiment A",
           "perimetre_cible": ["parking"], "perimetre_libelle": "Parking",
           "photos_urls": ["/uploads/tickets/41-1.jpg", "/uploads/tickets/41-2.jpg",
                           "/uploads/tickets/41-3.jpg", "/uploads/tickets/41-4.jpg"],
           "fichiers_urls": ["/uploads/tickets/0123456789abcdef0123456789abcdef_Devis%20plombier.pdf",
                             "/uploads/tickets/41-consignes.txt"],
           "peut_repondre": true, "peut_modifier": false, "peut_corriger": true,
           "prestataires": [], "peut_changer_prestataires": false,
           "suivi_actualite_libelle": "", "frequence_libelle": ""},
          {"id": 12, "numero": "A-0012", "titre": "Coupure d'eau jeudi de 9 h à 12 h",
           "description": "Le remplacement d'une vanne dans la cave du bâtiment A impose de couper l'eau froide et l'eau chaude jeudi matin, de 9 h à 12 h. Pensez à faire une réserve.",
           "categorie": "actualite", "categorie_libelle": "Actualité", "statut": "publie", "a_la_main": "", "prestataires_en_main": "",
           "statut_libelle": "Publiée", "priorite": "normale", "urgente": false, "close": false,
           "colonne_kanban": null, "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-10T08:00:00Z", "auteur_nom": "Le conseil syndical",
           "perimetre_cible": ["bat_a"], "perimetre_libelle": "Bâtiment A",
           "suivi_actualite": "ouvert", "suivi_actualite_libelle": "Ouvert", "frequence_libelle": ""},
          {"id": 38, "numero": "A-0038", "titre": "Ravalement de la façade côté rue",
           "description": "Le devis retenu en assemblée générale sera présenté au conseil syndical.",
           "categorie": "etude_travaux", "categorie_libelle": "Étude & travaux", "statut": "en_ag", "a_la_main": "AG", "prestataires_en_main": "",
           "statut_libelle": "À l’AG", "priorite": "normale", "urgente": false, "close": false,
           "colonne_kanban": "ag", "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-08T10:00:00Z", "auteur_nom": "Le conseil syndical",
           "perimetre_cible": ["bat_a"], "perimetre_libelle": "Bâtiment A", "peut_repondre": true,
           "suivi_actualite_libelle": "", "frequence_libelle": ""},
          {"id": 31, "numero": "A-0031", "titre": "Portail du garage remis en service",
           "description": "La télécommande fonctionne de nouveau après le remplacement de la carte électronique.",
           "categorie": "panne", "categorie_libelle": "Panne", "statut": "résolu", "a_la_main": "Résolu", "prestataires_en_main": "",
           "statut_libelle": "Résolu", "priorite": "normale", "urgente": false, "close": true,
           "colonne_kanban": "termine", "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-06T18:00:00Z", "auteur_nom": "Le conseil syndical",
           "perimetre_cible": ["parking"], "perimetre_libelle": "Parking",
           "suivi_actualite_libelle": "", "frequence_libelle": "", "agenda_propose": false},
          {"id": 44, "numero": "A-0044", "titre": "Ramonage des conduits de cheminée",
           "description": "Le ramoneur passe dans les caves du bâtiment B ; laissez l'accès aux conduits.",
           "categorie": "entretien", "categorie_libelle": "Entretien", "statut": "en_cours", "a_la_main": "Syndic", "prestataires_en_main": "",
           "statut_libelle": "Chez le syndic", "priorite": "normale", "urgente": false, "close": false,
           "colonne_kanban": "syndic", "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-11T00:00:00Z", "auteur_nom": "Le conseil syndical",
           "perimetre_cible": ["bat_b"], "perimetre_libelle": "Bâtiment B",
           "prestataire_id": 9, "prestataire_nom": "Ramonage Exemple (fictif)",
           "prestataires": [{"id": 9, "nom": "Ramonage Exemple (fictif)"}], "frequence_type": "fois_par_an",
           "frequence_valeur": 1, "frequence_libelle": "↺ 1×/an", "suivi_actualite_libelle": "",
           "debut": "2026-12-03T07:00:00Z", "fin": "2026-12-03T11:00:00Z", "agenda_propose": true},
          {"id": 45, "numero": "A-0045", "titre": "Contrôle annuel de l'ascenseur",
           "description": "Le contrôleur est passé ; son rapport sera transmis au conseil syndical.",
           "categorie": "entretien", "categorie_libelle": "Entretien", "statut": "en_cours", "a_la_main": "Syndic", "prestataires_en_main": "",
           "statut_libelle": "Chez le syndic", "priorite": "normale", "urgente": false, "close": false,
           "colonne_kanban": "syndic", "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-11-10T13:00:00Z", "auteur_nom": "Le conseil syndical",
           "perimetre_cible": ["bat_b"], "perimetre_libelle": "Bâtiment B",
           "prestataire_id": 1, "prestataire_nom": "Ascenseurs du Parc (fictif)",
           "prestataires": [{"id": 1, "nom": "Ascenseurs du Parc (fictif)"},
                            {"id": 2, "nom": "Contrôles Sécurité Exemple"}],
           "peut_changer_prestataires": false, "frequence_type": "fois_par_an",
           "frequence_valeur": 1, "frequence_libelle": "↺ 1×/an", "suivi_actualite_libelle": "", "contrat_id": 1,
           "contrat": {"id": 1, "libelle": "Maintenance des deux ascenseurs", "numero_contrat": "ASC-2024-118",
                       "frequence_type": "mois", "frequence_valeur": 1, "frequence_libelle": "↺ Mensuel"}},
          {"id": 47, "numero": "A-0047", "titre": "Le badge n'ouvre plus le portail du parking",
           "description": "Depuis lundi, mon badge ne déclenche plus le portail : je dois attendre qu'une voiture sorte.",
           "categorie": "bug", "categorie_libelle": "Bug", "statut": "ouvert", "a_la_main": "CS", "prestataires_en_main": "",
           "statut_libelle": "Ouvert", "priorite": "normale", "urgente": false, "close": false,
           "colonne_kanban": null, "nouveau": false, "nom_proprietaire": "",
           "cree_le": "2026-12-18T19:00:00Z", "auteur_nom": "Un résident du bâtiment A",
           "peut_repondre": true, "suivi_actualite_libelle": "", "frequence_libelle": ""}
        ]
        """#
    // swiftlint:enable line_length

    /// GET /tickets/41/evolutions → `[TicketEvolutionRead]` : l'Historique de l'affaire 41,
    /// servi à un résident — aucune entrée qu'il corrige ou efface (`peut_modifier`,
    /// `peut_supprimer`, #93). Le conseil et l'administrateur reçoivent leurs gestes du
    /// faux serveur (`ServiceSimule.servie`).
    static let evolutions = #"""
        [
          {"id": 1, "ticket_id": 41, "type": "etat", "cree_le": "2026-11-09T10:00:00Z",
           "auteur_nom": "Le conseil syndical", "ancien_statut": "ouvert", "nouveau_statut": "en_cours",
           "nouveau_statut_libelle": "Chez le syndic", "perimetre_precise_libelle": "",
           "etat_propose_libelle": "",
           "statut_avant": "ouvert", "peut_modifier": false, "peut_supprimer": false},
          {"id": 2, "ticket_id": 41, "type": "commentaire", "cree_le": "2026-11-09T11:00:00Z",
           "auteur_nom": "Le conseil syndical",
           "contenu": "<p>Le syndic est prévenu ; le plombier passe <strong>demain matin</strong>.</p>",
           "nouveau_statut_libelle": "", "perimetre_precise_libelle": "",
           "etat_propose_libelle": "",
           "statut_avant": "en_cours", "peut_modifier": false, "peut_supprimer": false},
          {"id": 3, "ticket_id": 41, "type": "reponse", "cree_le": "2026-11-09T13:00:00Z",
           "auteur_id": 21, "auteur_nom": "Le syndic",
           "contenu": "Intervention confirmée à 9 h. La vanne d'arrêt sera fermée une heure.",
           "fichiers_urls": ["/uploads/tickets/41-vanne.jpg",
                             "/uploads/tickets/0123456789abcdef0123456789abcdef_Devis%20plombier.pdf"],
           "nouveau_statut_libelle": "", "perimetre_precise_libelle": "",
           "etat_propose_libelle": "",
           "statut_avant": "en_cours", "peut_modifier": false, "peut_supprimer": false},
          {"id": 4, "ticket_id": 31, "type": "etat", "cree_le": "2026-11-07T09:30:00Z",
           "auteur_nom": "Le conseil syndical", "ancien_statut": "ouvert", "nouveau_statut": "résolu",
           "nouveau_statut_libelle": "Résolu", "perimetre_precise_libelle": "",
           "etat_propose_libelle": "",
           "contenu": "La carte électronique du portail a été remplacée.",
           "statut_avant": "ouvert", "peut_modifier": false, "peut_supprimer": false},
          {"id": 5, "ticket_id": 31, "type": "synthese", "cree_le": "2026-11-08T10:00:00Z",
           "auteur_nom": "Le conseil syndical", "nouveau_statut_libelle": "", "perimetre_precise_libelle": "",
           "etat_propose_libelle": "",
           "statut_avant": "résolu", "peut_modifier": false, "peut_supprimer": false}
        ]
        """#

    /// Le nombre de suites que CE lecteur voit : servi au-dessus du plancher (contrat 3.23.0,
    /// release v4.15.0 — coprofirst#3853).
    /// Relu dans le corps de GET /tickets (`AuDessusDeLaListe`).
    static let auDessus = AuDessusDuPlancher(schema: "TicketRead", champs: ["nombre_suites"], contrat: "3.23.0")

    /// Qui a la main (contrat 4.17.0, release v4.42.0 — coprofirst#4056), relu de même.
    static let auDessusDeLaMain = AuDessusDuPlancher(
        schema: "TicketRead", champs: ["a_la_main", "prestataires_en_main"], contrat: "4.17.0")

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "affaires", schema: "TicketRead", json: affaires),
        Reponse(nom: "evolutions", schema: "TicketEvolutionRead", json: evolutions),
        Reponse(nom: "agenda", schema: "AgendaServi", json: agenda),
        Reponse(nom: "reclassement", schema: "PropositionReclassement", json: reclassement),
    ]

    /// GET /tickets/44/agenda → `AgendaServi` : le rendez-vous que le serveur compose
    /// (`utils/rendez_vous`), dates en UTC, et les pages des agendas en ligne (hôte réservé).
    static let agenda = #"""
        {"uid": "affaire-44@demo.example.org", "titre": "Ramonage des conduits de cheminée",
         "debut": "2026-12-03T07:00:00Z", "fin": "2026-12-03T11:00:00Z",
         "lieu": "1 rue de l'Exemple, 75000 Paris — Bâtiment B",
         "description": "Le ramoneur passe dans les caves du bâtiment B ; laissez l'accès aux conduits.",
         "lien": "https://demo.example.org/tickets/44",
         "liens": {"google": "https://google.agenda.test/render?action=TEMPLATE",
                   "outlook": "https://outlook.agenda.test/compose",
                   "microsoft365": "https://microsoft365.agenda.test/compose",
                   "yahoo": "https://yahoo.agenda.test/?v=60"}}
        """#

    /// GET /tickets/47/reclassement → `PropositionReclassement` (#717) : l'éditeur propose de
    /// ranger le dossier Bug 47 en Panne — il parle du portail, pas du site. La pastille est
    /// celle que le serveur compose pour une panne de toute la copropriété.
    static let reclassement = #"""
        {"categorie": "panne", "libelle": "Panne",
         "lecture": {"cle": "copro_locataires", "icones": ["key-round", "user"],
          "court": "Copropriétaires + locataires", "long": "Copropriétaires et locataires",
          "titre": "Copropriétaires et locataires", "profils": ["occupants", "copro_bailleurs", "locataires"],
          "perimetre_reserve": false, "hors_perimetre": ["occupants", "copro_bailleurs", "locataires"],
          "du_perimetre": "", "phrase": "Lue par les copropriétaires et locataires, dans toute la copropriété.",
          "exclus": "Pas les bailleurs (mandataires).", "par_defaut": false, "avertissement": ""}}
        """#

    /// La proposition faite au dossier `id`, telle que le service réel la lirait ; `nil` sans
    /// proposition (le serveur sert `null`).
    static func propositionReclassement(_ id: Int) throws -> PropositionReclassement? {
        guard id == 47 else { return nil }
        return PropositionReclassement(
            try Relecture.generee(Components.Schemas.PropositionReclassement.self, json: reclassement))
    }

    /// L'affaire `id` telle que le service réel la lirait, puis ses évolutions.
    static func lue(_ id: Int) throws -> DetailAffaire? {
        let tickets = try Relecture.generee([Components.Schemas.TicketRead].self, json: affaires)
        guard let ticket = tickets.first(where: { $0.id == id }) else { return nil }
        let suites = try Relecture.generee([Components.Schemas.TicketEvolutionRead].self, json: evolutions)
        return DetailAffaire.lue(ticket, evolutions: suites.filter { $0.ticketId == id })
    }

    /// Le rendez-vous de l'affaire `id`, tel que le service réel le lirait ; `nil` sans
    /// rendez-vous à proposer (le serveur répond 404).
    static func rendezVous(_ id: Int) throws -> RendezVousAffaire? {
        guard id == 44 else { return nil }
        return RendezVousAffaire(try Relecture.generee(Components.Schemas.AgendaServi.self, json: agenda))
    }
}
#endif
