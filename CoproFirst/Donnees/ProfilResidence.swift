// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Qui est l'utilisateur DANS une résidence : son statut, ses rôles, son logement.
/// Ils diffèrent d'une copropriété à l'autre — chaque résidence garde le sien.
struct ProfilResidence: Codable, Hashable, Sendable {
    var statut: String?
    var roles: [String]
    /// « Bât. A, T3, 2ème » — le libellé du logement, TEL QUE LE SERVEUR LE SERT.
    ///
    /// Le serveur le compose (`libelle_logement` de `GET /auth/me`, contrat ≥ 1.2.0,
    /// CoproFirst ≥ 3.61.0, coprofirst#2500) : l'app l'affiche sans règle à elle. Absent
    /// ou `null` — serveur plus ancien, rien à dire — : rien ne s'affiche.
    var libelleLogement: String?
    /// Les PUBLICS du menu auxquels le compte appartient (`acces_menu` de GET /auth/me,
    /// contrat 2.11.0, coprofirst#3003) — calculés par le serveur, lus par `PagesOuvertes`
    /// (#355). `nil` : un profil gardé avant #355, jusqu'à sa relecture à l'ouverture.
    var accesMenu: [String]?
    /// La saisie d'une affaire qui s'applique au compte, `essentielle` ou `complete`
    /// (`saisie_affaire_effective`, contrat ≥ 1.14.0, #69) : le choix du Profil, sinon le
    /// défaut — calculé par le SERVEUR, l'app le lit. Facultatif : un profil gardé avant
    /// #69 se relit sans lui.
    var saisieAffaire: String?
    /// Conseil syndical ou administration, tel que le SERVEUR le juge (`est_moderateur`,
    /// contrat 1.25.0, #136) : lu par `DroitsOnglet`. `nil` (non servi, ou profil gardé
    /// avant #136, jusqu'à sa relecture) vaut « non », comme au site.
    var estModerateur: Bool?
    /// L'identifiant du compte dans cette résidence (`id` de `GET /auth/me`) : il dit quel
    /// compte de la liste d'« Utilisateurs » est celui du lecteur — la confirmation d'un
    /// geste de rôle dit alors « votre compte », comme le site (`pourSoi`, #94). Gardé
    /// avec le profil, au coffre ; la déconnexion l'efface (`oublierLeCompte`), le
    /// prochain `GET /auth/me` le redit. Facultatif : un profil gardé avant #94 se relit
    /// sans lui, et la confirmation dit alors « Cette personne recevra une notification. »
    var idCompte: Int?
    /// Le compte a refusé la mesure d'audience (`opt_out_telemetrie` de `GET /auth/me`) :
    /// l'app ne note alors aucune page vue (`MesureAudience`, coprofirst#2726). `nil` (profil
    /// gardé avant, jusqu'à sa relecture à l'ouverture) : refus inconnu, rien ne se note.
    var refusMesure: Bool?
    /// La question de la mesure d'audience attend sa réponse (`telemetrie_a_demander`, contrat 4.32.0,
    /// coprofirst#4226, #858). `nil` : la résidence ne la pose pas (serveur plus ancien), ou profil gardé
    /// d'avant — ni question, ni réponse à montrer.
    var mesureADemander: Bool?
    /// La fenêtre est à montrer à cette ouverture (`telemetrie_question_a_poser`, contrat 4.37.0,
    /// coprofirst#4255). `nil` : la résidence ne le dit pas — `mesureADemander` décide.
    var questionMesureAPoser: Bool?
    /// Un « Non » donné à l'ancien texte : rien n'est envoyé (`telemetrie_muette`, contrat 4.38.0,
    /// coprofirst#4287, #871). `nil` : la résidence ne compte pas sans nom — tout « Non » coupe l'envoi.
    var mesureMuette: Bool?
    /// La question revient, « Non » ayant changé de sens (`telemetrie_question_reposee`, contrat 4.38.0).
    var questionMesureReposee: Bool?
    /// Le mot de passe est TEMPORAIRE (`mot_de_passe_a_changer`, contrat 2.12.0, #377) : les
    /// deux comptes initiaux d'une installation neuve. Tant qu'il tient, l'app n'ouvre que
    /// « Choisir votre mot de passe » (`MotDePasseTemporaireView`) ; `nil` vaut « non ».
    var motDePasseAChanger: Bool?
    /// L'administrateur inscrit depuis coprofirst v4.17.0 n'a pas encore sa passkey
    /// (`passkey_a_enregistrer` de `GET /auth/me`, contrat 3.25.0, coprofirst#3823, #742) : le
    /// serveur lui refuse tout le reste (403), l'app n'ouvre que « Enregistrer votre passkey »
    /// (`PortePasskeyAEnregistrer`). `nil` (non servi, profil gardé d'avant) vaut « non ».
    var passkeyAEnregistrer: Bool?
    /// La langue CHOISIE par le compte (`langue` de `GET /auth/me`, contrat 3.1.0,
    /// coprofirst#3296) : « fr », « en », ou `nil` — suivre l'appareil. Elle se garde avec le
    /// profil de CETTE résidence : un compte d'une autre résidence a son propre choix (#540).
    var langue: String?
    /// Le mot de passe vient d'être réinitialisé, et des passkeys ou des comptes liés ouvrent encore le compte
    /// (`moyens_a_revoir` de `GET /auth/me`, contrat 4.34.0, #868). `nil` vaut « non ».
    var moyensARevoir: Bool?
    /// L'adresse d'un compte SANS mot de passe (créé par Google ou Apple, `sans_mot_de_passe`) : où part le
    /// lien qui en fait choisir un. `nil` pour tout compte qui en a un.
    var courrielSansMotDePasse: String?

    /// Les rôles comme l'en-tête de l'accueil les annonce : le statut, puis les rôles
    /// qui ajoutent quelque chose (`misEnAvant`), sans doublon — `EnteteAccueil.svelte`.
    var rolesAffiches: [String] {
        var libelles: [String] = []
        if let statut, RolesUtilisateur.libellesStatut[statut] != nil {
            libelles.append(RolesUtilisateur.libelleStatut(statut))
        }
        let tous = Set(roles)
        for role in RolesUtilisateur.misEnAvant where tous.contains(role) {
            libelles.append(RolesUtilisateur.libelleRole(role))
        }
        return libelles
    }
}

extension ProfilResidence {
    /// Le compte servi par `GET /auth/me`, `est_moderateur` compris (contrat 1.25.0, #136)
    /// — le MÊME branchement pour toute lecture du profil.
    init(_ moi: Components.Schemas.UserRead, corps: Data? = nil) {
        // Au-dessus du plancher. Sans réponse, le serveur sert aussi « refus » : les pages partent
        // pourtant, et il les compte sans le compte — seul un « Non » coupe l'envoi (#858).
        let accord = Relecture.auDessusDuPlancher(AccordServi.self, corps: corps)
        let aDemander = accord?.telemetrieADemander
        // Le libellé du logement, composé par le serveur (contrat ≥ 1.2.0, coprofirst#2500) :
        // affiché tel quel. Un serveur plus ancien ne le sert pas — `nil`, rien ne s'affiche.
        self.init(
            statut: moi.statut.brute, roles: (moi.roles ?? []) + [moi.role.brute],
            libelleLogement: moi.libelleLogement, accesMenu: moi.accesMenu ?? [],
            saisieAffaire: moi.saisieAffaireEffective, estModerateur: moi.estModerateur, idCompte: moi.id,
            refusMesure: aDemander == true ? false : moi.optOutTelemetrie ?? false,
            mesureADemander: aDemander, questionMesureAPoser: accord?.telemetrieQuestionAPoser,
            mesureMuette: accord?.telemetrieMuette, questionMesureReposee: accord?.telemetrieQuestionReposee,
            motDePasseAChanger: moi.motDePasseAChanger ?? false,
            passkeyAEnregistrer: moi.passkeyAEnregistrer, langue: moi.langue, moyensARevoir: moi.moyensARevoir,
            courrielSansMotDePasse: moi.sansMotDePasse == true ? moi.email : nil)
    }

    private struct AccordServi: Decodable, Sendable {
        let telemetrieADemander: Bool?
        let telemetrieQuestionAPoser: Bool?
        let telemetrieMuette: Bool?
        let telemetrieQuestionReposee: Bool?
    }
}

/// Ce qui tient la résidence ouverte derrière une porte, d'après le compte servi : le mot de
/// passe temporaire d'abord (le serveur admet son changement avant tout, comme le site), puis
/// la passkey à enregistrer — l'ordre de l'Android (#742).
enum PorteDuCompte: Hashable, Sendable {
    case motDePasse, passkey
    /// La revue des moyens d'entrer (#868) : la seule que le serveur ne tient pas — jamais tirée du compte
    /// gardé, posée par la connexion (`Parcours.porteDuCompte`).
    case moyens
}

extension ProfilResidence {
    /// La porte que le compte impose, ou `nil` : la résidence s'ouvre.
    var porte: PorteDuCompte? {
        if motDePasseAChanger == true { return .motDePasse }
        if passkeyAEnregistrer == true { return .passkey }
        return nil
    }
}

extension ProfilResidence {
    /// L'envoi des pages vues est-il coupé ? Là où la résidence compte sans nom, un « Non, anonyme » les
    /// laisse partir et seul `mesureMuette` coupe ; ailleurs, tout refus coupe. `nil` : inconnu.
    var mesureCoupee: Bool? { mesureMuette ?? refusMesure }
}

extension RolesUtilisateur {
    /// Une clé inconnue — servie par une installation plus récente — se dit par sa phrase
    /// de repli, jamais par son code (#449, comme l'Android).
    static func libelleRole(_ role: String) -> String {
        libellesRole[role] ?? libellesHerites[role] ?? libellesStatut[role] ?? ReplisServis.role
    }

    static func libelleStatut(_ statut: String) -> String {
        libellesStatut[statut] ?? libellesHerites[statut] ?? libellesRole[statut] ?? ReplisServis.statut
    }

    /// Un statut que l'app connaît (ou aucun) : un statut servi par une installation plus
    /// récente n'ouvre pas les onglets réservés aux non-locataires ni aux non-gestionnaires (#450).
    static func statutConnu(_ statut: String) -> Bool {
        statut.isEmpty || libellesStatut[statut] != nil || libellesHerites[statut] != nil
    }
}
