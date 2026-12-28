// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// L'état de « Utilisateurs » : la liste chargée, ses filtres (recherche, type, compte)
/// et les gestes. Un geste réussi change la liste comme le serveur l'a changée.
@MainActor
@Observable
final class EtatUtilisateursAdmin {
    enum FiltreCompte: String, CaseIterable, Identifiable {
        case tous, actifs, enAttente
        var id: Self { self }
    }

    private(set) var phase = PhaseFile.chargement
    private(set) var comptes: [UtilisateurAdmin] = []
    private(set) var enCours: Int?
    var recherche = ""
    /// Un statut de compte (`TablesAdmin.ordreStatutsCompte`), ou tous.
    var statut: String?
    var compte = FiltreCompte.tous

    func charger(_ service: any ServiceUtilisateursAdmin, _ installation: Installation) async {
        do {
            comptes = try await service.utilisateurs(installation)
            phase = .pret
        } catch {
            if phase != .pret {
                phase = .erreur(ErreurService.phrase(error, sinon: TextesUtilisateursAdmin.erreur))
            }
        }
    }

    /// Les comptes retenus, triés par nom puis prénom (`comparerParNom` du site).
    var affiches: [UtilisateurAdmin] {
        comptes.filter { u in
            (statut == nil || u.statut == statut)
                && (compte == .tous || (compte == .actifs) == u.actif)
                && Recherche.contientTousLesMots([u.prenom, u.nom, u.email], recherche)
        }
        .sorted(by: Self.parNom)
    }

    /// `comparerParNom` du site : par nom, puis prénom, sans casse ni accents ; un compte
    /// sans nom en dernier.
    nonisolated static func parNom(_ a: UtilisateurAdmin, _ b: UtilisateurAdmin) -> Bool {
        let (nomA, nomB) = (a.nom.trimmingCharacters(in: .whitespaces), b.nom.trimmingCharacters(in: .whitespaces))
        if nomA.isEmpty != nomB.isEmpty { return !nomA.isEmpty }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let francais = Locale(identifier: "fr_FR")
        let parNom = nomA.compare(nomB, options: options, locale: francais)
        if parNom != .orderedSame { return parNom == .orderedAscending }
        return a.prenom.compare(b.prenom, options: options, locale: francais) == .orderedAscending
    }

    /// Les membres du conseil syndical, sur toute la liste.
    var membresDuConseil: Int { comptes.filter { $0.roles.contains("conseil_syndical") }.count }

    func compte(_ id: Int) -> UtilisateurAdmin? { comptes.first { $0.id == id } }

    /// Interdire ou réautoriser : l'état SERVI remplace l'ancien ; l'annonce le dit.
    func basculerCommunaute(
        _ utilisateur: UtilisateurAdmin, _ service: any ServiceUtilisateursAdmin, _ installation: Installation
    ) async throws -> String {
        enCours = utilisateur.id
        defer { enCours = nil }
        let interdire = !utilisateur.ban.banni
        let ban = try await service.bannirCommunaute(utilisateur.id, interdit: interdire, dans: installation)
        if let rang = comptes.firstIndex(where: { $0.id == utilisateur.id }) { comptes[rang].ban = ban }
        let nom = utilisateur.nomAffiche
        guard interdire else { return TextesUtilisateursAdmin.reautorise(nom) }
        return ban.interdit
            ? TextesUtilisateursAdmin.banniDefinitivement(nom) : TextesUtilisateursAdmin.banniUnMois(nom)
    }

    /// Un geste de rôle servi, puis la LISTE relue : les gestes d'un compte dépendent des
    /// autres (un rôle ne se retire jamais à son dernier titulaire, `gestes_roles`).
    func changerRole(
        _ utilisateur: UtilisateurAdmin, _ offert: GesteDeRole, _ service: any ServiceUtilisateursAdmin,
        _ installation: Installation, motDePasse: String? = nil
    ) async throws -> String {
        enCours = utilisateur.id
        defer { enCours = nil }
        try await service.changerRole(
            utilisateur.id, role: offert.role, geste: offert.geste, motDePasse: motDePasse, dans: installation)
        await charger(service, installation)
        return TextesUtilisateursAdmin.roleChange(offert, utilisateur.nomAffiche)
    }

    /// Le nouveau nom confirmé, puis la liste relue : elle seule sert `ancien_nom`.
    func confirmerNom(
        _ utilisateur: UtilisateurAdmin, _ service: any ServiceUtilisateursAdmin, _ installation: Installation
    ) async throws -> String {
        enCours = utilisateur.id
        defer { enCours = nil }
        try await service.confirmerNom(utilisateur.id, dans: installation)
        await charger(service, installation)
        return TextesUtilisateursAdmin.compteMisAJour
    }

    func relancerRapprochement(
        _ utilisateur: UtilisateurAdmin, _ service: any ServiceUtilisateursAdmin, _ installation: Installation
    ) async throws -> PhraseAvis {
        enCours = utilisateur.id
        defer { enCours = nil }
        let annonce = try await service.relancerRapprochement(utilisateur.id, dans: installation)
        await charger(service, installation)
        return annonce
    }

    func supprimer(
        _ utilisateur: UtilisateurAdmin, _ service: any ServiceUtilisateursAdmin, _ installation: Installation
    ) async throws -> String {
        enCours = utilisateur.id
        defer { enCours = nil }
        try await service.supprimerUtilisateur(utilisateur.id, dans: installation)
        comptes.removeAll { $0.id == utilisateur.id }
        return TextesUtilisateursAdmin.supprime(utilisateur.nomAffiche)
    }
}

/// Les mots de « Utilisateurs », repris du site (`OngletUtilisateurs.svelte`,
/// `FiltresUtilisateurs.svelte`, `#lib/comptes.ts`).
enum TextesUtilisateursAdmin {
    static var erreur: String { Langue.texte("Impossible d’afficher les utilisateurs") }
    static var recherche: String { Langue.texte("Rechercher un nom, un e-mail…") }
    static var aucunResultat: String { Langue.texte("Aucun résultat") }
    static var type: String { Langue.texte("Type") }
    static var tousTypes: String { Langue.texte("Tous types") }
    static var tousComptes: String { Langue.texte("Tous comptes") }
    static var actifs: String { Langue.texte("Actifs") }
    static var enAttente: String { Langue.texte("En attente") }
    static var actif: String { Langue.texte("Actif") }
    static var emailNonVerifie: String { Langue.texte("Email non vérifié") }
    /// Deux phrases entières : tous les comptes affichés, ou une partie.
    static func compteur(_ affiches: Int, _ total: Int, _ conseil: Int) -> String {
        let (point, nombre, conseil) = (Separateur.point, FormatsDuSite.nombre(total), FormatsDuSite.nombre(conseil))
        guard affiches != total else {
            return Langue.texte("\(nombre) comptes\(point)\(conseil) au conseil syndical")
        }
        let retenus = FormatsDuSite.nombre(affiches)
        return Langue.texte("\(retenus) sur \(nombre)\(point)\(conseil) au conseil syndical")
    }
    static func bailleur(_ nom: String) -> String { Langue.texte("Bailleur : \(nom)") }
    static func purgeAvertie(_ date: String) -> String { Langue.texte("Inactif, averti le \(date)") }
    static var purgeAide: String {
        Langue.texte("Supprimé trente jours après cet avertissement s'il ne se reconnecte pas.")
    }

    // La fiche
    static var fermer: String { Langue.texte("Fermer") }
    static var identite: String { Langue.texte("Compte") }
    static var email: String { Langue.texte("E-mail") }
    static var statut: String { Langue.texte("Type") }
    static var batiment: String { Langue.texte("Bâtiment") }
    static var inscription: String { Langue.texte("Inscription") }
    static var derniereConnexion: String { Langue.texte("Dernière connexion") }
    static var etiquettes: String { Langue.texte("Rattachements") }
    static var communaute: String { Langue.texte("Communauté") }
    static var autorisee: String { Langue.texte("Autorisée") }
    static var banniPourDeBon: String { Langue.texte("Banni définitivement") }
    static func banniJusquAu(_ date: String) -> String { Langue.texte("Banni jusqu'au \(date) (probatoire)") }
    static var interdire: String { Langue.texte("Interdire la communauté") }
    static var autoriser: String { Langue.texte("Autoriser la communauté") }
    static var rapprochement: String { Langue.texte("Rejouer l'auto-match des lots") }
    static var supprimer: String { Langue.texte("Supprimer le compte") }
    static func confirmerSuppression(_ nom: String, _ email: String) -> String {
        Langue.texte("Le compte de \(nom) (\(email)) sera supprimé définitivement.")
    }
    static var surLeSite: String {
        Langue.texte("Modifier la fiche, ajouter ou retirer un rôle et l'accueil d'un arrivant se font sur le site.")
    }
    /// Quand l'installation sert les gestes de rôle (contrat 1.18.0) : ils sont ici.
    static var surLeSiteSansRoles: String {
        Langue.texte("Modifier la fiche et l'accueil d'un arrivant se font sur le site.")
    }

    // Les gestes de rôle (`GestesRolesCompte.svelte`, `OngletUtilisateurs.svelte`)
    static var gestesRoles: String { Langue.texte("Rôles") }
    /// Le nom d'un rôle sur son bouton : « CS » pour le conseil syndical, comme le site,
    /// son libellé (`RolesUtilisateur`, généré) pour les autres.
    static func roleCourt(_ role: String) -> String {
        role == "conseil_syndical" ? Langue.texte("CS") : RolesUtilisateur.libelleRole(role)
    }
    /// Un rôle dont le geste servi est inconnu de l'app (#450) : « Opérateur : À voir sur le site ».
    static func gesteInconnu(_ role: String) -> String {
        let (libelle, repli) = (RolesUtilisateur.libelleRole(role), ReplisServis.valeur)
        return Langue.texte("\(libelle) : \(repli)")
    }
    /// « + CS », « – Admin » : le tiret demi-cadratin du site.
    static func bouton(_ offert: GesteDeRole) -> String {
        (offert.geste == .ajouter ? "+ " : "– ") + roleCourt(offert.role)
    }
    /// « Ajouter le rôle Admin » — ce que VoiceOver lit du bouton, et le début de sa question.
    static func actionRole(_ offert: GesteDeRole) -> String {
        let role = RolesUtilisateur.libelleRole(offert.role)
        return offert.geste == .ajouter
            ? Langue.texte("Ajouter le rôle \(role)") : Langue.texte("Retirer le rôle \(role)")
    }
    /// La question de la confirmation : le nom servi du compte, ou « votre compte » (`ConfirmationRole`).
    /// Deux phrases entières : « Ajouter le rôle Admin à … ? », « Retirer le rôle Admin de … ? ».
    static func confirmerRole(_ offert: GesteDeRole, _ destinataire: String) -> String {
        let role = RolesUtilisateur.libelleRole(offert.role)
        return offert.geste == .ajouter
            ? Langue.texte("Ajouter le rôle \(role) à \(destinataire) ?")
            : Langue.texte("Retirer le rôle \(role) de \(destinataire) ?")
    }
    static var notifie: String { Langue.texte("Cette personne recevra une notification.") }
    // Le mot de passe d'un rôle et le nom changé (#859) — `QuestionRole.svelte` et
    // `FormulaireUtilisateur.svelte` de coprofirst 4.62.0.
    static var prevenus: String { Langue.texte("Tous les administrateurs en seront prévenus par courriel.") }
    static var votreMotDePasse: String { Langue.texte("Votre mot de passe") }
    static var sansMotDePasse: String {
        Langue.texte(
            """
            Votre compte n’a pas de mot de passe : vous en choisissez un par un lien reçu par courriel. Google ou \
            Apple continuera de vous connecter.
            """)
    }
    static var recevoirLeLien: String { Langue.texte("Recevoir le lien") }
    static func lienParti(_ courriel: String) -> String {
        Langue.texte(
            """
            Un lien vient de partir à \(courriel). Il vous fait choisir votre mot de passe ; vous vous \
            reconnecterez ensuite.
            """)
    }
    static func aChangeDeNom(_ nom: String) -> String { Langue.texte("A changé de nom, avant : \(nom)") }
    static var confirmerNouveauNom: String { Langue.texte("Confirmer son nouveau nom") }
    static var compteMisAJour: String { Langue.texte("Utilisateur mis à jour.") }
    // Le compte du lecteur et l'instance commune (#94) — `OngletUtilisateurs.svelte` et
    // `GestesRolesCompte.svelte` de coprofirst, absents de `tables-clients.json`.
    static var votreCompte: String { Langue.texte("votre compte") }
    static var perdraLAdministration: String { Langue.texte("Vous perdrez aussitôt l'accès à l'administration.") }
    static var garderaLaSupervision: String { Langue.texte("Vous n'y garderez que la supervision de la plateforme.") }
    static var operateurParExploitant: String { Langue.texte("Opérateur désigné par l’exploitant") }
    static var confirmer: String { Langue.texte("Confirmer") }

    // Les annonces
    static func banniDefinitivement(_ nom: String) -> String {
        Langue.texte("\(nom) banni définitivement de la communauté.")
    }
    static func banniUnMois(_ nom: String) -> String {
        Langue.texte("\(nom) banni de la communauté pour 1 mois (probatoire).")
    }
    static func reautorise(_ nom: String) -> String { Langue.texte("\(nom) réautorisé à la communauté.") }
    static func supprime(_ nom: String) -> String { Langue.texte("\(nom) supprimé.") }
    static func roleChange(_ offert: GesteDeRole, _ nom: String) -> String {
        let role = RolesUtilisateur.libelleRole(offert.role)
        return offert.geste == .ajouter
            ? Langue.texte("Rôle \(role) ajouté à \(nom).") : Langue.texte("Rôle \(role) retiré de \(nom).")
    }

    /// Les rattachements d'un compte (`ETIQUETTES_COMPTE`), dans l'ordre du site — calculés :
    /// leurs mots se lisent dans la langue appliquée (#540).
    static var etiquettesCompte: [EtiquetteCompte] {
        [
            EtiquetteCompte(
                cle: "loti", libelle: Langue.texte("Loti"), ok: Langue.texte("Rattaché à au moins un lot"),
                manque: Langue.texte("Aucun lot rattaché")),
            EtiquetteCompte(
                cle: "tc", libelle: Langue.texte("TC"), ok: Langue.texte("Porte une télécommande"),
                manque: Langue.texte("Un parking, mais aucune télécommande"),
                sansObjet: Langue.texte("Sans objet : aucun parking")),
            EtiquetteCompte(
                cle: "vigik", libelle: "Vigik",  // langue : une marque, la même dans toutes les langues
                ok: Langue.texte("Porte un badge Vigik"), manque: Langue.texte("Un appartement, mais aucun Vigik"),
                sansObjet: Langue.texte("Sans objet : aucun appartement")),
            EtiquetteCompte(
                cle: "bail", libelle: Langue.texte("Bail"), ok: Langue.texte("Un bail enregistré"),
                manque: Langue.texte("Bailleur ou locataire, mais aucun bail enregistré"),
                sansObjet: Langue.texte("Sans objet : ni bailleur, ni locataire")),
        ]
    }
}

/// Un rattachement d'un compte (`ETIQUETTES_COMPTE`) : son libellé, et ce que dit chacun
/// des trois états que le serveur sert (`ok`, `manque`, `sans_objet`).
struct EtiquetteCompte {
    let cle: String
    let libelle: String
    let ok: String
    let manque: String
    var sansObjet = ""

    func texte(_ etat: String) -> String {
        switch etat {
        case "ok": ok
        case "manque": manque
        default: sansObjet
        }
    }
}
