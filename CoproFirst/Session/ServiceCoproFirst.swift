// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que les écrans demandent à une installation. Deux réalisations : le client
/// généré (`ServiceAPI`) et une API simulée pour les aperçus et les tests
/// (`ServiceSimule`) — aucun écran n'appelle le réseau lui-même.
protocol ServiceCoproFirst: DecouvreInstallation {
    /// GET /config/logo.png : les octets du logo demandé (`Installation.logo(sombre:)`) —
    /// une route publique.
    func logo(_ demande: LogoDemande) async throws -> Data
    /// POST /auth/login : ouvre la session de cette installation (cookies). Le mot de
    /// passe ne part qu'à un hôte passé par `GardeHote` (#82).
    func connecter(_ hote: HoteConfirme, email: String, motDePasse: String) async throws
    /// Par où la passkey se présente à cette installation (`PasskeysDeLApp.voie`, #725, #804).
    func voieDeLaPasskey(_ installation: Installation) -> VoiePasskey
    /// POST /auth/passkeys/connexion/defi, la passkey présentée par l'appareil, puis POST
    /// /auth/passkeys/connexion : la même session que le mot de passe. Rend l'adresse du
    /// compte entré ; `ErreurPasskey.annulee` quand la personne ferme la feuille.
    func connecterParPasskey(_ installation: Installation) async throws -> String?
    /// La page de connexion de l'installation, ouverte dans le navigateur du système, puis POST
    /// /auth/app/session contre le code reçu : la même session que le mot de passe (#804). La
    /// page ne s'ouvre que chez un hôte passé par `GardeHote`.
    func connecterParLeNavigateur(_ hote: HoteConfirme) async throws -> CompteEntre
    /// `/.well-known/apple-app-site-association` déclare-t-il l'app (`PreuveAASA`) ?
    func preuve(_ adresse: URL) async -> PreuveHote
    /// Une session gardée au Trousseau pour cette installation ?
    func aUneSessionGardee(_ installation: Installation) -> Bool
    /// Reprend la session gardée, après Face ID (POST /auth/refresh).
    func reprendre(_ installation: Installation) async throws
    /// Après la première connexion : garder la session au Trousseau, sous Face ID —
    /// et dire ce qui la protège vraiment (`nil` : elle n'a pas pu être gardée, #84).
    func activerFaceID(_ installation: Installation) async -> ProtectionSession?
    /// GET /flux : le fil de la résidence, celui du tableau de bord du site. Sur une
    /// `periode` (`du`, `au`, jours de Paris inclus, 31 au plus), les cartes que le serveur
    /// range à ces jours, chacune avec son `jourServi` (coprofirst#2834, la semaine #277).
    func fil(_ installation: Installation, periode: ClosedRange<Date>?) async throws -> [ElementDuFil]
    /// Entrer dans la démo sous un personnage, d'un toucher — ou `nil` quand aucune
    /// route ne sert ses identifiants (coprofirst#2460) : l'écran pré-remplit alors.
    func entrerEnDemo(_ code: String) async throws -> Installation?
    /// GET /tickets/{id}, ses évolutions (l'Historique), ses messages (le fil) et ses droits.
    func affaire(_ id: Int, dans installation: Installation) async throws -> DetailAffaire
    /// POST /tickets/{id}/messages : un message du fil (`TicketMessage`), comme le site.
    func repondre(_ texte: String, a affaire: Int, dans installation: Installation) async throws
    /// GET /documents/{id}/télécharger : le fichier, écrit dans un dossier temporaire.
    func document(_ id: Int, nom: String?, dans installation: Installation) async throws -> URL
    /// Un fichier protégé (`/uploads/…`) — photo ou pièce jointe —, lu avec la session de l'installation.
    func fichierProtege(_ chemin: String, dans installation: Installation) async throws -> Data
    /// GET /auth/me : statut et rôles dans CETTE résidence.
    func profil(_ installation: Installation) async throws -> ProfilResidence
    /// Se déconnecter, à une seule porte : POST /auth/logout (le serveur révoque le
    /// jeton), puis TOUJOURS l'effacement local — jeton du Trousseau, cookies, session
    /// HTTP de cet hôte. Rend `false` si le serveur n'a pas pu être joint.
    func deconnecter(_ installation: Installation) async -> Bool
    /// L'effacement local seul, sans requête : le compte n'existe plus (#875).
    func oublierLaSession(_ installation: Installation)
    /// Le signal d'une session que le serveur refuse en cours d'usage : le parcours
    /// l'écoute et ramène à la connexion.
    var sessionsRefusees: SessionsRefusees { get }
}
