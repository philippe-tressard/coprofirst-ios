// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Le service réel : le client GÉNÉRÉ depuis le contrat, une session HTTP par
/// installation. Les jetons voyagent en cookies (HttpOnly, posés par le serveur) ;
/// la session est éphémère — en mémoire —, et le jeton de rafraîchissement est
/// recopié au Trousseau pour la prochaine ouverture (coprofirst#2457).
final class ServiceAPI: ServiceCoproFirst {
    let sessions: SessionsParHote
    /// LA porte du renouvellement de session, partagée par toutes les requêtes (#81).
    let renouvellement: Renouvellement
    /// Une session refusée en cours d'usage (#248) : ce qu'elle gardait s'efface, le parcours
    /// ramène à la connexion.
    var sessionsRefusees: SessionsRefusees { renouvellement.refusees }
    /// Les lectures gardées pour la consultation hors ligne (#101) — `Session/LectureGardee/`.
    let lectures: LecturesGardees
    /// Le transport d'un test (un serveur simulé) ; `nil` : la session HTTP de chaque hôte.
    private let transport: (@Sendable (URL) -> any ClientTransport)?
    /// Le geste de l'appareil qui présente une passkey (#725) : la feuille d'iOS, ou celle d'un test.
    let presentateur: any PresentateurPasskey
    /// Le navigateur du système, où s'ouvre la page de connexion (#804), ou celui d'un test.
    let navigateur: any NavigateurDeConnexion

    init(
        transport: (@Sendable (URL) -> any ClientTransport)? = nil, sessions: SessionsParHote = SessionsParHote(),
        lectures: LecturesGardees = .appareil,
        presentateur: (any PresentateurPasskey)? = nil, navigateur: (any NavigateurDeConnexion)? = nil
    ) {
        self.transport = transport
        self.sessions = sessions
        self.lectures = lectures
        self.presentateur = presentateur ?? PresentateurSysteme()
        self.navigateur = navigateur ?? NavigateurSysteme()
        renouvellement = Renouvellement()
        // Inscrit le premier : le jeton mort et la lecture gardée partent avant le retour à
        // la connexion, qui proposerait sinon Face ID pour une session déjà refusée.
        renouvellement.refusees.ecouter { [lectures] hote in Self.oublierCeQuiEstGarde(hote, lectures) }
    }

    func decouvrir(_ adresse: URL) async throws -> Installation {
        try await Decouverte.lire(adresse, client: client(adresse))
    }

    func connecter(_ hote: HoteConfirme, email: String, motDePasse: String) async throws {
        let sortie = try await appeler {
            try await client(hote.installation.adresse).postAuthLogin(
                body: .json(.init(email: email, password: motDePasse)))
        }
        switch sortie {
        case .ok:
            // La session vit en mémoire ; elle ne va au Trousseau que si l'utilisateur
            // accepte Face ID (activerFaceID).
            break
        case .unprocessableContent:
            throw ErreurService.identifiantsRefuses
        case .undocumented(let statut, let reponse):
            // 403 se dit par la phrase du serveur : l'administrateur qui entre par sa passkey
            // (« utilisez « Se connecter avec une passkey » », #725), l'adresse à vérifier.
            throw statut == 403 ? await Self.refusALEntree(statut, reponse) : ErreurService.depuis(statut: statut)
        }
    }

    func aUneSessionGardee(_ installation: Installation) -> Bool {
        Trousseau.contient(pour: installation.hote)
    }

    func reprendre(_ installation: Installation) async throws {
        guard
            let jeton = Trousseau.lire(
                pour: installation.hote, raison: Langue.texte("Ouvrir votre espace à \(installation.nom)"))
        else { throw ErreurService.sessionExpiree }
        poserCookie("refresh_token", valeur: jeton.enClair, installation)
        // La porte du 401 (`Renouvellement`) : le jeton neuf y remplace l'ancien au Trousseau.
        guard try await appeler({ try await renouveler(installation.adresse) }) else {
            // Session refusée : le jeton ET la lecture gardée s'effacent, par la même porte (#101).
            oublierCeQuiEstGarde(installation)
            throw ErreurService.sessionExpiree
        }
    }

    func activerFaceID(_ installation: Installation) async -> ProtectionSession? {
        guard let jeton = cookie("refresh_token", installation.adresse) else { return nil }
        let protection = Trousseau.enregistrer(JetonMasque(jeton), pour: installation.hote)
        return Trousseau.contient(pour: installation.hote) ? protection : nil
    }

    func fil(_ installation: Installation, periode: ClosedRange<Date>?) async throws -> [ElementDuFil] {
        let requete = Operations.GetFlux.Input.Query(
            du: periode.map { FormatsDuSite.jourISO($0.lowerBound) },
            au: periode.map { FormatsDuSite.jourISO($0.upperBound) })
        let sortie = try await appeler { try await client(installation.adresse).getFlux(query: requete) }
        switch sortie {
        case .ok(let ok):
            return try ok.body.json.items?.map(ElementDuFil.init(item:)) ?? []
        case .unprocessableContent:
            throw ErreurService.inattendue(422)
        case .undocumented(let statut, _):
            throw statut == 401 ? ErreurService.sessionExpiree : ErreurService.depuis(statut: statut)
        }
    }

    /// Aucune route ne sert les identifiants publics de la démo : pas d'entrée directe.
    func entrerEnDemo(_ code: String) async throws -> Installation? { nil }

    // MARK: - Session HTTP de chaque installation

    /// Le client généré de l'installation à cette adresse — un 401 s'y renouvelle (#81),
    /// et ses lectures passent par LA porte des lectures gardées (#101), la plus
    /// extérieure : elle voit la réponse finale, renouvellement compris.
    func client(_ adresse: URL) -> Client {
        client(adresse, middlewares: [garderLesLectures(adresse), renouvelerSurRefus(adresse)])
    }

    /// Le client d'une route PUBLIQUE, lue comme une page du site (le logo, #345) : ni
    /// renouvellement, ni porte des lectures gardées — rien n'en est écrit sur l'appareil,
    /// et elle part encore pendant une consultation hors ligne.
    func clientPublic(_ adresse: URL) -> Client { client(adresse, middlewares: []) }

    private func client(_ adresse: URL, middlewares: [any ClientMiddleware]) -> Client {
        let middlewares = middlewares + [PoserLaLangue()]
        if let transport {
            return ClientCoproFirst.client(
                installation: adresse, transport: transport(adresse), middlewares: middlewares)
        }
        return ClientCoproFirst.client(
            installation: adresse, session: sessions.session(pour: adresse), middlewares: middlewares)
    }

    func appeler<T>(_ appel: () async throws -> T) async throws -> T {
        do {
            return try await appel()
        } catch {
            if let refus = await Self.refusSousValidation(error) { throw refus }
            let cause = ClientCoproFirst.cause(error)
            DiagnosticDecodage.noter(cause)
            throw ErreurService.depuis(cause)
        }
    }

    func cookie(_ nom: String, _ adresse: URL) -> String? {
        sessions.cookies(adresse).first { $0.name == nom }?.value
    }

    private func poserCookie(_ nom: String, valeur: String, _ installation: Installation) {
        guard
            let cookie = HTTPCookie(properties: [
                .name: nom, .value: valeur, .domain: installation.hote, .path: "/", .secure: "TRUE",
            ])
        else { return }
        sessions.session(pour: installation.adresse).configuration.httpCookieStorage?.setCookie(cookie)
    }
}

/// Une URLSession éphémère par hôte : cookies en mémoire, jamais partagés.
final class SessionsParHote: @unchecked Sendable {
    private var parHote: [String: URLSession] = [:]
    private let verrou = NSLock()
    /// Le serveur d'un test, à la place du réseau ; vide dans l'app.
    private let protocoles: [AnyClass]

    init(protocoles: [AnyClass] = []) { self.protocoles = protocoles }

    /// La clé d'un hôte : sa session HTTP, son renouvellement.
    static func cle(_ adresse: URL) -> String { adresse.host() ?? adresse.absoluteString }

    func session(pour adresse: URL) -> URLSession {
        verrou.withLock {
            let hote = Self.cle(adresse)
            if let existante = parHote[hote] { return existante }
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.httpCookieAcceptPolicy = .onlyFromMainDocumentDomain
            if !protocoles.isEmpty { configuration.protocolClasses = protocoles }
            let session = URLSession(configuration: configuration)
            parHote[hote] = session
            return session
        }
    }

    /// Retire la session de cet hôte ; la prochaine requête en ouvre une neuve, vide.
    func retirer(_ adresse: URL) -> URLSession? {
        verrou.withLock { parHote.removeValue(forKey: Self.cle(adresse)) }
    }

    func cookies(_ adresse: URL) -> [HTTPCookie] {
        session(pour: adresse).configuration.httpCookieStorage?.cookies(for: adresse) ?? []
    }
}
