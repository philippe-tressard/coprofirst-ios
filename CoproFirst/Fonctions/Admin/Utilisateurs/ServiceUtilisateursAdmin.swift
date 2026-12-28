// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que l'onglet « Utilisateurs » demande à une installation (#16) : tous les comptes,
/// et les gestes que l'app porte — interdire ou réautoriser la communauté, donner ou
/// retirer un rôle, relancer le rapprochement des lots, supprimer. Les gestes de rôle
/// sont ceux que le SERVEUR sert avec chaque compte (`gestes_roles`, contrat 1.18.0,
/// coprofirst#2618, #89) : l'app ne recompose pas la règle. De la fiche, l'app confirme le
/// seul nouveau nom (#859) ; la modifier et l'accueil d'un arrivant restent au site. Réalisé par `ServiceAPI` (client généré) et
/// `ServiceSimule`.
protocol ServiceUtilisateursAdmin: Sendable {
    /// GET /admin/utilisateurs (conseil et administration).
    func utilisateurs(_ installation: Installation) async throws -> [UtilisateurAdmin]
    /// POST /admin/utilisateurs/{id}/ajouter-role | retirer-role (administration) — un
    /// geste SERVI (`gestes_roles`) ; la liste se relit ensuite, les gestes d'un compte
    /// dépendant des autres. `motDePasse` : celui de la personne qui agit, pour un rôle que le
    /// serveur dit « sous preuve » (contrat 4.34.0, #859) ; `nil` pour les autres.
    func changerRole(
        _ id: Int, role: String, geste: GesteRole, motDePasse: String?, dans installation: Installation
    ) async throws
    /// POST /auth/mot-de-passe-oublie — le lien qui fait choisir un mot de passe à qui n'en a pas (#868).
    func envoyerLienDeMotDePasse(a courriel: String, dans installation: Installation) async throws
    /// PATCH /admin/utilisateurs/{id} (administration) — `nom_confirme` seul : le nom que la
    /// personne a changé elle-même est le bon (contrat 4.34.0, #859).
    func confirmerNom(_ id: Int, dans installation: Installation) async throws
    /// PATCH /admin/utilisateurs/{id}/ban-communaute (administration) — rend l'état servi.
    func bannirCommunaute(_ id: Int, interdit: Bool, dans installation: Installation) async throws -> BanCommunaute
    /// POST /admin/utilisateurs/{id}/auto-match (conseil et administration) — l'annonce
    /// du serveur, avec son ton.
    func relancerRapprochement(_ id: Int, dans installation: Installation) async throws -> PhraseAvis
    /// DELETE /admin/utilisateurs/{id} (administration) — définitif.
    func supprimerUtilisateur(_ id: Int, dans installation: Installation) async throws
}

extension ContexteOnglet {
    var serviceUtilisateurs: (any ServiceUtilisateursAdmin)? { service as? any ServiceUtilisateursAdmin }
}

/// Un compte, tel que l'administration le lit (`UtilisateurAdminRead`).
struct UtilisateurAdmin: Hashable, Sendable, Identifiable {
    let id: Int
    var prenom: String
    var nom: String
    var email: String
    var statut: String
    /// Les rôles portés ; `role` seul si la liste est vide (`aRole` du site).
    var roles: [String]
    var actif: Bool
    var emailVerifie: Bool
    var batimentNom: String?
    /// Le bailleur d'un locataire.
    var nomProprietaire: String?
    var aDesLots: Bool
    /// Loti, TC, Vigik, Bail : `ok`, `manque` ou `sans_objet`, par le serveur.
    var etiquettes: [String: String]
    var ban: BanCommunaute
    /// Les gestes de rôle servis (`gestes_roles`, contrat 1.18.0) ; aucun d'un modèle
    /// construit hors du serveur.
    var gestesRoles: [GesteDeRole] = []
    /// Les rôles dont le geste servi est inconnu de l'app (#450) : dits « à voir sur le site ».
    var gestesInconnus: [String] = []
    /// Averti de sa suppression pour inactivité ; s'efface à la reconnexion.
    var purgeAvertieLe: Date?
    var derniereConnexion: Date?
    var creeLe: Date
    /// `nom_affiche` servi (contrat 1.25.0, #135).
    var nomServi: String?
    /// `ancien_nom` : la personne a changé de nom et l'administration ne l'a pas confirmé
    /// (contrat 4.34.0, #859). Non servi : rien.
    var ancienNom: String?
    /// `gestes_roles.sous_preuve` : les rôles qu'on ne donne qu'avec son mot de passe
    /// (contrat 4.34.0, #859). Non servi : aucun.
    var rolesSousPreuve: [String] = []

    /// « Prénom NOM » servi.
    var nomAffiche: String { FormatsDuSite.nom(servi: nomServi) }

    /// La règle de `QuestionRole.svelte` : donner un rôle « sous preuve », jamais le retirer.
    func demandeMotDePasse(_ offert: GesteDeRole) -> Bool {
        offert.geste == .ajouter && rolesSousPreuve.contains(offert.role)
    }
}

/// Ce que le serveur dit de l'accès d'un compte à la communauté.
struct BanCommunaute: Hashable, Sendable {
    var interdit: Bool
    var jusquAu: Date?
    /// `communaute_banni` : exclu À CET INSTANT, jugé à l'heure du serveur (contrat
    /// 1.18.0) — jamais à l'heure du téléphone (#87). Non servi : non.
    var banni = false
}

/// Un geste de rôle, tel que le serveur le sert et que sa route le nomme.
enum GesteRole: String, Hashable, Sendable {
    case ajouter, retirer
}

/// Un geste de rôle offert sur un compte (`gestes_roles`, `utils/gestes_roles` du
/// serveur) : le rôle, tel que la route le nomme, et ce qu'on peut en faire.
struct GesteDeRole: Hashable, Sendable, Identifiable {
    let role: String
    let geste: GesteRole
    var id: String { role }
}

extension GesteDeRole {
    /// Les gestes servis (`gestes_roles`, contrat 1.18.0), dans l'ordre du site
    /// (`GestesRolesCompte.svelte`) ; un rôle sans geste n'offre rien.
    static func servis(_ lus: Components.Schemas.GestesRoles) -> [GesteDeRole] {
        lus.parRole.compactMap { role, geste in
            geste.flatMap(GesteRole.init).map { GesteDeRole(role: role, geste: $0) }
        }
    }

    /// Les rôles dont le geste servi est INCONNU de l'app (une installation plus récente, #444) :
    /// rien à offrir, mais le rôle n'est pas « sans geste » — sinon la fiche dirait à tort
    /// l'opérateur « désigné par l'exploitant » (#450).
    static func inconnus(_ lus: Components.Schemas.GestesRoles) -> [String] {
        lus.parRole.compactMap { role, geste in geste.flatMap { GesteRole(rawValue: $0) == nil ? role : nil } }
    }
}

private extension Components.Schemas.GestesRoles {
    /// Chaque rôle et son geste brut, dans l'ordre du site (`GestesRolesCompte.svelte`).
    var parRole: [(String, String?)] {
        [("conseil_syndical", conseilSyndical?.brute), ("admin", admin?.brute), ("operateur", operateur?.brute)]
    }
}

extension UtilisateurAdmin {
    /// Un compte servi, gestes de rôle, bannissement et nom affiché compris — le MÊME
    /// branchement pour le service réel et l'API simulée.
    init(_ lu: Components.Schemas.UtilisateurAdminRead) {
        let roles = lu.roles ?? []
        self.init(
            id: lu.id, prenom: lu.prenom, nom: lu.nom, email: lu.email, statut: lu.statut.brute,
            roles: roles.isEmpty ? [lu.role.brute] : roles, actif: lu.actif, emailVerifie: lu.emailVerifie ?? false,
            batimentNom: lu.batimentNom, nomProprietaire: lu.nomProprietaire, aDesLots: lu.hasLots,
            etiquettes: [
                "loti": lu.etiquettes.loti, "tc": lu.etiquettes.tc, "vigik": lu.etiquettes.vigik,
                "bail": lu.etiquettes.bail,
            ],
            ban: BanCommunaute(
                interdit: lu.communauteInterdit ?? false, jusquAu: lu.communauteBanJusquAu,
                banni: lu.communauteBanni ?? false),
            gestesRoles: GesteDeRole.servis(lu.gestesRoles), gestesInconnus: GesteDeRole.inconnus(lu.gestesRoles),
            purgeAvertieLe: lu.purgeAvertieLe,
            derniereConnexion: lu.derniereConnexion, creeLe: lu.creeLe, nomServi: lu.nomAffiche)
    }
}

/// Ce qu'un compte sert au-dessus du plancher (contrat 4.34.0, #859), relu dans le corps.
struct CompteAuDessus: Decodable, Sendable {
    struct Gestes: Decodable, Sendable { var sousPreuve: [String]? }
    let id: Int
    var ancienNom: String?
    var gestesRoles: Gestes?
}

extension UtilisateurAdmin {
    /// La liste servie, complétée de ce que le corps porte au-dessus du plancher — le MÊME
    /// branchement pour le service réel et l'API simulée.
    static func lus(_ generes: [Components.Schemas.UtilisateurAdminRead], corps: Data?) -> [UtilisateurAdmin] {
        let auDessus = Relecture.auDessusDuPlancher([CompteAuDessus].self, corps: corps) ?? []
        let parId = Dictionary(auDessus.map { ($0.id, $0) }) { premier, _ in premier }
        return generes.map { lu in
            var compte = UtilisateurAdmin(lu)
            compte.ancienNom = parId[lu.id]?.ancienNom
            compte.rolesSousPreuve = parId[lu.id]?.gestesRoles?.sousPreuve ?? []
            return compte
        }
    }
}

extension BanCommunaute {
    /// L'état que rend un geste (`UserRead`), avec `communaute_banni` s'il est servi.
    init(_ lu: Components.Schemas.UserRead) {
        self.init(
            interdit: lu.communauteInterdit ?? false, jusquAu: lu.communauteBanJusquAu,
            banni: lu.communauteBanni ?? false)
    }
}
