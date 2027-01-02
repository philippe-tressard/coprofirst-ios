// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Une installation simulée, pour les aperçus et les tests d'interface : aucune
/// requête ne part. Tout y est inventé — aucun nom de personne, aucune adresse réelle.
final class ServiceSimule: ServiceCoproFirst, @unchecked Sendable {
    /// Une résidence inventée, à sa palette (bouteille), avec la barre par défaut du site.
    static let residence = Installation(
        adresse: URL(string: "https://tilleuls.example.com")!, nom: "Résidence Les Tilleuls", aUnLogo: false,
        codePalette: "bouteille", versionContrat: VersionContrat.plancher.description, demonstration: false)
    /// La démonstration, telle que la simule l'app (sans requête) — au contrat qu'elle sert.
    static let demo = Installation(
        adresse: URL(string: "https://demo.coprofirst.fr")!, nom: "Résidence Les Glycines", aUnLogo: false,
        versionContrat: VersionContrat.plancher.description, demonstration: true)

    /// La résidence que sert la découverte (GET /config simulé) : `residence`, ou celle
    /// qu'un argument de lancement a changée (`-logo-residence`, #70).
    var residenceServie = ServiceSimule.residence
    /// `-demande-suppression` : une demande déposée avant l'effacement immédiat attend (#875).
    var demandeDeSuppressionDeposee = false
    /// La photo de profil (#893) : `-photo-choisie` remplace le sélecteur, `-photo-refusee`, `-delai-photo`,
    /// `-photo-presente` (le compte en a déjà une).
    var photoSimulee: String?
    var photoChoisieDEssai = false
    var photoRefusee = false
    var delaiPhoto: Duration = .milliseconds(300)
    /// Le marque-page du parcours simulé, effacé à la déconnexion comme par la vraie porte.
    var marques: MarquesPages?
    /// Le délai d'une réponse : assez pour voir le squelette, pas pour attendre.
    private let delai: Duration
    /// Le délai du détail d'une affaire ; `-delai-detail <ms>` l'allonge, pour jouer le
    /// runner lent de la CI (#98).
    var delaiDetail: Duration = .milliseconds(500)
    /// Les hôtes dont on s'est déconnecté : leur fil n'est plus lisible.
    private var deconnectes: Set<String> = []
    /// Le signal d'une session refusée ; les tests le donnent eux-mêmes.
    let sessionsRefusees = SessionsRefusees()
    private let verrou = NSLock()
    /// Le profil servi par la résidence inventée (un compte du conseil syndical). Sa saisie
    /// d'une affaire est le défaut du serveur sans choix — Essentielle pour tous (#2615).
    /// Son compte est Camille (`FixturesUtilisateursAdmin`, `id` 11) : « Utilisateurs » y
    /// reconnaît le lecteur (#94). Ses publics du menu sont ceux que `acces_du_menu` du
    /// serveur sert à un membre du conseil (#355) ; `-compte` les change avec le compte.
    var profilSimule = ProfilResidence(
        statut: "copropriétaire_résident", roles: ["résident", "propriétaire", "conseil_syndical"],
        libelleLogement: "Bât. A, T3, 2ème", accesMenu: ["tous", "resident", "cs", "cs-ou-aidant"],
        saisieAffaire: "essentielle", estModerateur: true, idCompte: 11, refusMesure: false,
        mesureADemander: false)

    /// L'horloge du faux serveur : l'instant d'un geste simulé se lit ICI, qu'un essai pose loin (#941).
    /// Aucune année ne s'en déduit — celle d'un exercice vient des réponses simulées.
    private let horloge: @Sendable () -> Date
    var maintenant: Date { horloge() }

    init(delai: Duration = .milliseconds(450), horloge: @escaping @Sendable () -> Date = { .now }) {
        self.delai = delai
        self.horloge = horloge
    }

    func decouvrir(_ adresse: URL) async throws -> Installation {
        try await Task.sleep(for: delai)
        switch adresse.host() {
        case "inconnue.example.com": throw ErreurService.hoteInconnu
        case "injoignable.example.com": throw ErreurService.injoignable
        case "ancienne.example.com":
            // Une installation sous le plancher (#83) : la découverte doit le dire.
            var ancienne = residenceServie
            (ancienne.adresse, ancienne.versionContrat) = (adresse, "1.12.0")
            return ancienne
        case "demo.coprofirst.fr": return Self.demo
        default:
            var installation = residenceServie
            installation.adresse = adresse
            return installation
        }
    }

    func connecter(_ hote: HoteConfirme, email: String, motDePasse: String) async throws {
        verrou.withLock { motsDePasseRecus.append(hote.installation.adresse) }
        try await Task.sleep(for: delai)
        if motDePasse == "refuse" { throw ErreurService.identifiantsRefuses }
        // L'administrateur qui entre par sa passkey (#725) : le 403 et la phrase du serveur.
        if motDePasse == "passkey" { throw ErreurService.refus(.init(phrase: Self.passkeyExigee)) }
        ouvrirSession(hote.installation)
    }

    /// La phrase du serveur au mot de passe seul d'un administrateur qui a sa passkey.
    static let passkeyExigee =
        "Ce compte d’administrateur se connecte avec sa passkey : utilisez « Se connecter avec une passkey »."

    /// La session de cet hôte s'ouvre — par le mot de passe ou par une passkey.
    func ouvrirSession(_ installation: Installation) {
        _ = verrou.withLock { deconnectes.remove(installation.hote) }
    }

    /// Ce que présente l'appareil simulé (`-passkey reussie|annulee|refusee`, #725) ; `nil` :
    /// la connexion par passkey ne s'offre pas.
    var passkeySimulee: IssuePasskeySimulee?
    /// La résidence hors des domaines de l'app : sa passkey passe par le navigateur (#804).
    var passkeyParNavigateur = false

    /// Les adresses qui ont reçu un mot de passe, dans l'ordre (#82).
    var adressesAyantRecuUnMotDePasse: [URL] { verrou.withLock { motsDePasseRecus } }
    private var motsDePasseRecus: [URL] = []

    /// La résidence inventée et la démo déclarent l'app ; `sans-app.example.com` sert un
    /// fichier qui ne la déclare pas ; tout autre hôte n'en sert aucun (#82).
    func preuve(_ adresse: URL) async -> PreuveHote {
        try? await Task.sleep(for: delai)
        switch adresse.host() {
        case residenceServie.hote, Self.demo.hote: return .declaree
        case "sans-app.example.com": return .sansLApp
        default: return .absente
        }
    }

    func aUneSessionGardee(_ installation: Installation) -> Bool {
        verrou.withLock { gardees.contains(installation.hote) }
    }

    /// Les sessions « gardées » après Face ID — la simulation du Trousseau.
    private var gardees: Set<String> = []
    /// Face ID annulé à chaque demande (`-faceid-refuse`) : la session reste gardée,
    /// rien ne s'ouvre — comme `Trousseau.lire` qui rend `nil`.
    var refuserFaceID = false
    /// Ce qui protège la session gardée (`-protection appareil|aucune`, #84) : d'office, la
    /// biométrie que l'appareil sait faire — Touch ID sur un iPad Air ou mini (#223).
    var protectionSimulee: ProtectionSession = .biometrie(Biometrie.materiel.nom ?? "Face ID")

    /// Une session gardée d'un passage précédent (`-ecran retour`).
    func garder(_ installation: Installation) {
        verrou.withLock { _ = gardees.insert(installation.hote) }
    }

    /// L'appareil sans réseau (`-hors-ligne`) : Face ID passe, la reprise échoue (#101).
    var horsLigneSimule = false
    /// Ce que l'appareil « garde » de la résidence pour la consultation hors ligne — les
    /// lectures inventées en tiennent lieu (`Session/LectureGardee/ServiceHorsLigne+Simule`).
    var lectureSimulee = LectureDisponible.aucune
    /// Au retour du réseau, le serveur refuse la session (un compte révoqué).
    var repriseRefusee = false
    /// La fiche de la copropriété jamais saisie (`-fiche-absente`) : le 404 de `GET /copropriete` (#645).
    var ficheAbsente = false
    /// Une rubrique de la Fiche qui ne se lit pas (`-rubrique-en-panne plans`, #936).
    var rubriqueEnPanne: RubriqueFiche?
    /// Les « fermée sans réponse » reçues (#858), et de quoi les faire échouer.
    var fermeturesDeQuestion = 0
    var reportsDeQuestion = 0
    var fermetureRefusee = false
    /// La lecture du compte (`-delai-profil <ms>`) : lente, comme un vrai réseau (#858).
    var delaiProfil = Duration.milliseconds(200)

    func reprendre(_ installation: Installation) async throws {
        guard aUneSessionGardee(installation), !refuserFaceID else { throw ErreurService.sessionExpiree }
        if horsLigneSimule { throw ErreurService.horsLigne }
        _ = verrou.withLock { deconnectes.remove(installation.hote) }
    }

    func activerFaceID(_ installation: Installation) async -> ProtectionSession? {
        garder(installation)
        return protectionSimulee
    }

    func profil(_ installation: Installation) async throws -> ProfilResidence {
        try await Task.sleep(for: delaiProfil)
        try exigerSession(installation)
        return profilSimule
    }

    func deconnecter(_ installation: Installation) async -> Bool {
        try? await Task.sleep(for: .milliseconds(200))
        oublierLaSession(installation)
        return !horsLigneSimule
    }

    func oublierLaSession(_ installation: Installation) {
        verrou.withLock {
            _ = deconnectes.insert(installation.hote)
            gardees.remove(installation.hote)
            // Comme `oublierCeQuiEstGarde` : le jeton, la lecture gardée, le marque-page et les
            // photos en mémoire partent ensemble.
            lectureSimulee = .aucune
        }
        marques?.effacer(installation.hote)
        ImagesGardees.oublierLesPhotos(de: installation.hote)
    }

    /// Une installation simulée dont on s'est déconnecté refuse, comme `get_current_user`.
    func exigerSession(_ installation: Installation) throws {
        if !aUneSessionOuverte(installation) { throw ErreurService.sessionExpiree }
    }

    /// La session de cet hôte est-elle ouverte (pas de déconnexion depuis) ?
    func aUneSessionOuverte(_ installation: Installation) -> Bool {
        !verrou.withLock { deconnectes.contains(installation.hote) }
    }

    func fil(_ installation: Installation, periode: ClosedRange<Date>?) async throws -> [ElementDuFil] {
        try await Task.sleep(for: delai)
        try exigerSession(installation)
        guard let periode else { return Apercu.fil }
        return Apercu.filDeLaPeriode(periode)
    }

    func entrerEnDemo(_ code: String) async throws -> Installation? {
        try await Task.sleep(for: delai)
        return Self.demo
    }
}
#endif
