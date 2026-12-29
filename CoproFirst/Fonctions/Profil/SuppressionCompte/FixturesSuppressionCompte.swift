// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
// Les conséquences sont des phrases entières du serveur : une chaîne JSON ne se coupe pas, et
// le juge des données simulées (`verifier-fixtures.py`) lit le JSON tel qu'écrit, sans
// continuation de ligne Swift.
// swiftlint:disable line_length
/// Ce que l'API simulée sert pour la demande de suppression (#166) — en JSON, à la forme
/// de la route, lu par le type GÉNÉRÉ puis par le même branchement que le service réel.
/// Les conséquences sont celles du serveur (`CONSEQUENCES` de `utils/demande_suppression`,
/// coprofirst v3.126.9, #3134, texte inchangé jusqu'à v3.127.4) : l'app ne les écrit nulle
/// part ailleurs. Ce texte est AU-DESSUS du plancher (v3.126.5), choix du 28/11/2026 (#407) :
/// le contrat ne change pas, seules les phrases servies ; la dernière se compose côté serveur
/// du même délai que `delai_annonce_jours`.
enum FixturesSuppressionCompte {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /auth/demande-suppression → `EtatDemandeSuppression`, sans demande en cours (la clé est absente : le
    /// contrat ne déclare pas `demande` nullable).
    static let etat = #"""
        {
          "delai_annonce_jours": 30,
          "consequences": [
            "Votre compte et vos données personnelles sont effacés : profil, liens à vos lots, demandes de badge et de modification, notifications, sessions et appareils, petites annonces, avis, délégations et mandats, baux de vos lots, signalements et masques, historique de navigation.",
            "Les badges d'accès restent attachés à leur lot : seul le lien à votre nom est retiré.",
            "Ce que vous avez écrit ou publié dans la vie collective de la résidence — dossiers et leurs messages, consultations et votes, idées et soutiens, réponses dans les échanges, documents et rapports, règles de la résidence, annonces du hall, questions au règlement, évaluations des prestataires — reste, sans votre nom : il est attribué à « Ancien résident ».",
            "L'effacement est définitif. Vous pouvez retirer votre demande tant que l'administration ne l'a pas traitée.",
            "L'administration de la résidence la traite sous 30 jours au plus."
          ]
        }
        """#

    /// Le même, annoncé par `effacement_immediat=true` à une installation qui efface aussitôt (`CONSEQUENCES` et
    /// `RAISONS`, coprofirst v4.67.0, #4291).
    static let etatImmediat = #"""
        {
          "delai_annonce_jours": 30,
          "consequences": [
            "La suppression est prise en compte immédiatement, sans retour arrière.",
            "Votre compte et vos données personnelles sont effacés : profil, liens à vos lots, demandes de badge et de modification, notifications, sessions et appareils, petites annonces, avis, délégations et mandats, baux de vos lots, signalements et masques, réponses sur votre arrivée ou votre achat, suivi de votre départ, historique de navigation.",
            "Les badges d'accès restent attachés à leur lot : seul le lien à votre nom est retiré.",
            "Ce que vous avez écrit ou publié dans la vie collective de la résidence — dossiers et leurs messages, consultations et votes, idées et soutiens, réponses dans les échanges, documents et rapports, règles de la résidence, annonces du hall, questions au règlement, évaluations des prestataires — reste, sans votre nom : il est attribué à « Ancien résident ».",
            "Ce que chacun a écrit n'est pas modifié : votre nom peut y rester, la politique de confidentialité donne des exemples.",
            "L'historique des baux et des lots loués, commentaires compris, reste lui aussi, sans votre nom d'auteur, pendant la durée que donne la politique de confidentialité."
          ],
          "raisons": [
            {"code": "vente", "libelle": "Vente"},
            {"code": "depart_locataire", "libelle": "Départ du locataire"},
            {"code": "autre", "libelle": "Autre"}
          ]
        }
        """#
    // swiftlint:enable line_length

    /// Le refus du dernier administrateur (`exiger_un_autre_titulaire`, coprofirst v4.67.0).
    static let dernierAdministrateur =
        "Il ne resterait plus aucun compte Admin : accordez d'abord ce rôle à un autre compte."

    /// POST /auth/demande-suppression → `DemandeSuppressionRead`.
    static let demande = #"""
        {"id": 1, "statut": "ouverte", "cree_le": "2026-11-12T09:00:00Z", "traitee_le": null, "delai_annonce_jours": 30}
        """#

    /// Le même POST, qui efface aussitôt.
    static let compteEfface = #"""
        {"id": 2, "statut": "traitee", "cree_le": "2026-12-28T09:00:00Z", "traitee_le": "2026-12-28T09:00:00Z",
         "delai_annonce_jours": 30, "compte_efface": true}
        """#

    /// En démonstration : le geste aboutit, le compte reste.
    static let compteConserve = #"""
        {"id": 2, "statut": "traitee", "cree_le": "2026-12-28T09:00:00Z", "traitee_le": "2026-12-28T09:00:00Z",
         "delai_annonce_jours": 30, "compte_efface": false}
        """#

    /// Chaque réponse et le schéma de sa route, pour le juge (`scripts/verifier-fixtures.py`).
    static let parSchema: [Reponse] = [
        Reponse(nom: "etat", schema: "EtatDemandeSuppression", json: etat),
        Reponse(nom: "etatImmediat", schema: "EtatDemandeSuppression", json: etatImmediat),
        Reponse(nom: "demande", schema: "DemandeSuppressionRead", json: demande),
        Reponse(nom: "compteEfface", schema: "DemandeSuppressionRead", json: compteEfface),
        Reponse(nom: "compteConserve", schema: "DemandeSuppressionRead", json: compteConserve),
    ]

    static func etatLu() throws -> EtatSuppressionCompte {
        EtatSuppressionCompte(
            try Relecture.generee(Components.Schemas.EtatDemandeSuppression.self, json: etat), immediat: false)
    }

    static func etatImmediatLu() throws -> EtatSuppressionCompte {
        EtatSuppressionCompte(
            try Relecture.generee(Components.Schemas.EtatDemandeSuppression.self, json: etatImmediat), immediat: true)
    }

    static func traitee(efface: Bool) throws -> DemandeSuppressionCompte {
        DemandeSuppressionCompte(
            try Relecture.generee(
                Components.Schemas.DemandeSuppressionRead.self, json: efface ? compteEfface : compteConserve))
    }

    static func demandeLue() throws -> DemandeSuppressionCompte {
        DemandeSuppressionCompte(try Relecture.generee(Components.Schemas.DemandeSuppressionRead.self, json: demande))
    }
}
#endif
