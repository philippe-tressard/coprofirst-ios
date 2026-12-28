// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que dit la confirmation d'un geste de rôle — la modale du site
/// (`OngletUtilisateurs.svelte`, coprofirst v3.88.1) : la question, puis sa suite.
///
/// Sur le compte du lecteur (`pourSoi` : l'`id` servi par `GET /auth/me`, gardé avec le
/// profil, #94), la question dit « votre compte », et la suite ce qu'il perd en se
/// retirant l'administration ; rien sur ses autres rôles. Sur un autre compte, son nom
/// servi, et la notification qu'il recevra. Un lecteur inconnu (profil gardé avant #94)
/// n'est le titulaire d'aucun compte : la confirmation dit la notification.
struct ConfirmationRole: Equatable {
    let question: String
    let suite: String?
    /// Un rôle donné avec son mot de passe prévient tous les administrateurs (#859).
    let prevenus: String?

    init(_ offert: GesteDeRole, sur compte: UtilisateurAdmin, lecteur: Int?) {
        let pourSoi = lecteur == compte.id
        let destinataire = pourSoi ? TextesUtilisateursAdmin.votreCompte : compte.nomAffiche
        question = TextesUtilisateursAdmin.confirmerRole(offert, destinataire)
        prevenus = compte.demandeMotDePasse(offert) ? TextesUtilisateursAdmin.prevenus : nil
        if !pourSoi {
            suite = TextesUtilisateursAdmin.notifie
        } else if offert.geste == .retirer, offert.role == "admin" {
            suite =
                compte.roles.contains("operateur")
                ? TextesUtilisateursAdmin.garderaLaSupervision : TextesUtilisateursAdmin.perdraLAdministration
        } else {
            suite = nil
        }
    }
}

extension UtilisateurAdmin {
    /// « Opérateur désigné par l'exploitant » (`GestesRolesCompte.svelte`) : ce que l'écran
    /// DIT, pas ce qu'il offre — sur une instance commune (`operateur_par_exploitant` servi
    /// par `GET /config`), un compte actif qui porte le rôle et dont le serveur n'offre aucun
    /// geste d'opérateur. Aucun geste n'en dépend (#94). Un geste servi que l'app ne connaît
    /// pas est un geste : il ne fait pas dire « désigné par l'exploitant » (#450).
    func operateurDesigneParLExploitant(instanceCommune: Bool) -> Bool {
        guard instanceCommune, actif, roles.contains("operateur") else { return false }
        return !gestesRoles.contains { $0.role == "operateur" } && !gestesInconnus.contains("operateur")
    }
}
