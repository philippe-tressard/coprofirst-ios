// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// L'annuaire que l'API simulée sert à « Annuaire CS & Syndic » — le JSON de
/// `/admin/annuaire/cs` et `/admin/annuaire/syndic`, lu par les types GÉNÉRÉS puis par le
/// MÊME branchement que le service réel, et jugé contre le contrat par
/// `scripts/verifier-fixtures.py`.
///
/// Tout est inventé : des noms qui n'appartiennent à personne, des numéros de la plage
/// réservée à la fiction (01 99 00 …), des adresses `example.com`.
enum FixturesAnnuaireCS {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /admin/annuaire/cs → `CompositionConseil`.
    static let conseil = #"""
        {"ag_annee": 2026, "ag_date": "2026-06-12", "whatsapp_url": "https://chat.whatsapp.com/exemple",
         "membres": [
           {"id": 31, "ordre": 0, "genre": "Mme", "prenom": "Alix", "nom": "Exemple", "nom_affiche": "Alix Exemple",
            "batiment_id": 1, "batiment_nom": "A", "etage": 2, "etage_libelle": "2ᵉ étage",
            "est_gestionnaire_site": true, "est_president": true, "photo_url": null, "user_id": 7,
            "inscrit_nom_affiche": "Alix EXEMPLE", "lien_a_revoir": false},
           {"id": 32, "ordre": 1, "genre": "Mr", "prenom": "Basile", "nom": "Fictif", "nom_affiche": "Basile Fictif",
            "batiment_id": 1, "batiment_nom": "A", "etage": null, "etage_libelle": "",
            "est_gestionnaire_site": false, "est_president": false, "photo_url": null, "user_id": null,
            "inscrit_nom_affiche": null, "lien_a_revoir": false},
           {"id": 33, "ordre": 2, "genre": "Mme", "prenom": "Céleste", "nom": "Inventé",
            "nom_affiche": "Céleste Inventé",
            "batiment_id": 2, "batiment_nom": "B", "etage": 0, "etage_libelle": "Rez-de-chaussée",
            "est_gestionnaire_site": false, "est_president": false, "photo_url": null, "user_id": 9,
            "inscrit_nom_affiche": "Céleste INVENTÉ", "lien_a_revoir": false}
         ]}
        """#

    /// GET /admin/annuaire/syndic → `InfoSyndicAdmin`.
    static let syndic = #"""
        {"nom_syndic": "Cabinet Exemple Gestion", "nom_syndic_source": "contrat",
         "adresse": "1 rue de l'Exemple, 75000 Paris", "site_web": "https://syndic.example.com",
         "membres": [
           {"id": 35, "ordre": 0, "genre": "Mme", "prenom": "Désirée", "nom": "Modèle", "nom_affiche": "Désirée Modèle",
            "fonction": "Gestionnaire de copropriété", "email": "gestion@example.com",
            "telephone": "01 99 00 12 34,01 99 00 12 35", "telephones": ["01 99 00 12 34", "01 99 00 12 35"],
            "est_principal": true, "photo_url": null, "user_id": null,
            "inscrit_nom_affiche": null, "lien_a_revoir": false},
           {"id": 36, "ordre": 1, "genre": "Mr", "prenom": "Eudes", "nom": "Fictif", "nom_affiche": "Eudes Fictif",
            "fonction": "Comptable", "email": "compta@example.com", "telephone": "01 99 00 56 78",
            "telephones": ["01 99 00 56 78"], "est_principal": false, "photo_url": null, "user_id": null,
            "inscrit_nom_affiche": null, "lien_a_revoir": false}
         ]}
        """#

    /// GET /admin/annuaire/rapprochement?nom=Exemple&prenom=Alix → `Rapprochement` : l'inscrit n° 7 et
    /// son logement, l'étage en clair à la forme du serveur v3.88.1 (`etage_libelle`,
    /// contrat 1.21.0, #127). Tout autre nom ne désigne personne.
    static let rapprochementExemple = #"""
        {"user_id": 7, "batiment_id": 1, "batiment_nom": "A", "etage": 2, "etage_libelle": "2ème étage",
         "inscrit_nom_affiche": "Alix EXEMPLE", "lien_a_revoir": false}
        """#

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "conseil", schema: "CompositionConseil", json: conseil),
        Reponse(nom: "syndic", schema: "InfoSyndicAdmin", json: syndic),
        Reponse(nom: "rapprochementExemple", schema: "Rapprochement", json: rapprochementExemple),
    ]

    // MARK: - Lus comme le client généré les lit, branchés comme le service réel

    static func conseilLu() throws -> ConseilCS {
        ConseilCS(try Relecture.generee(Components.Schemas.CompositionConseil.self, json: conseil))
    }

    static func syndicLu() throws -> SyndicCS {
        SyndicCS(try Relecture.generee(Components.Schemas.InfoSyndicAdmin.self, json: syndic))
    }

    /// Comme le serveur : le logement se lit au nom ; l'inscrit, au prénom ET au nom (coprofirst#4368, #907) —
    /// sans prénom, ou à un autre prénom, aucun.
    static func rapprochementLu(_ nom: String, prenom: String?) throws -> Rapprochement {
        guard dit(nom, "Exemple") else { return Rapprochement() }
        var trouve = Rapprochement(
            try Relecture.generee(Components.Schemas.Rapprochement.self, json: rapprochementExemple))
        if inscrit(prenom: prenom, nom: nom) == nil { (trouve.userId, trouve.inscrit) = (nil, nil) }
        return trouve
    }

    /// Les inscrits de l'API simulée que l'annuaire relie.
    private static let inscrits = [
        7: (prenom: "Alix", nom: "Exemple", affiche: "Alix EXEMPLE"),
        9: (prenom: "Céleste", nom: "Inventé", affiche: "Céleste INVENTÉ"),
    ]

    static func inscrit(prenom: String?, nom: String?) -> Int? {
        inscrits.first { dit(prenom ?? "", $0.value.prenom) && dit(nom ?? "", $0.value.nom) }?.key
    }

    static func nomDeLInscrit(_ userId: Int?) -> String? {
        userId.flatMap { inscrits[$0]?.affiche }
    }

    /// Comme le serveur : ni le prénom ni le nom de la fiche ne sont ceux de l'inscrit lié.
    static func aRevoir(_ userId: Int?, prenom: String?, nom: String?) -> Bool {
        guard let lie = userId.flatMap({ inscrits[$0] }) else { return false }
        return !dit(prenom ?? "", lie.prenom) && !dit(nom ?? "", lie.nom)
    }

    private static func dit(_ saisi: String, _ attendu: String) -> Bool {
        saisi.trimmingCharacters(in: .whitespaces).localizedCaseInsensitiveCompare(attendu) == .orderedSame
    }
}
#endif
