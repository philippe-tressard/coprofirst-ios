// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import AuthenticationServices
import UIKit

/// Le navigateur du système, où la personne présente sa passkey à la page de l'installation
/// (#804). Le service réel en tient un (`NavigateurSysteme`) ; un test en pose un autre.
protocol NavigateurDeConnexion: Sendable {
    /// Ouvre la page et rend l'adresse de retour que le système a livrée à l'app.
    @MainActor func ouvrir(_ page: URL) async throws -> URL
}

/// `ASWebAuthenticationSession`, en session ÉPHÉMÈRE : la page n'a besoin d'aucun cookie, et
/// iOS ne demande pas « … souhaite utiliser … pour se connecter ». Le retour `https` n'est
/// livré qu'à une app associée à son domaine (`RetourDeConnexion`).
@MainActor
final class NavigateurSysteme: NSObject, NavigateurDeConnexion {
    private var suite: CheckedContinuation<URL, any Error>?
    /// Gardée le temps du parcours : rien d'autre ne la retient.
    private var session: ASWebAuthenticationSession?

    /// Créé avec le service, hors de l'acteur principal : rien n'y est encore touché.
    nonisolated override init() { super.init() }

    func ouvrir(_ page: URL) async throws -> URL {
        // Une seule demande à la fois : un second toucher ne relance rien.
        guard suite == nil else { throw ErreurPasskey.annulee }
        guard #available(iOS 17.4, *) else { throw ErreurPasskey.impossible }
        let session = ASWebAuthenticationSession(
            url: page, callback: .https(host: RetourDeConnexion.hote, path: RetourDeConnexion.chemin)
        ) { @Sendable [weak self] retour, erreur in
            let issue: Result<URL, any Error> = retour.map(Result.success) ?? .failure(Self.erreur(erreur))
            Task { @MainActor in self?.terminer(issue) }
        }
        session.prefersEphemeralWebBrowserSession = true
        session.presentationContextProvider = self
        self.session = session
        return try await withCheckedThrowingContinuation { suite in
            self.suite = suite
            if !session.start() { terminer(.failure(ErreurPasskey.impossible)) }
        }
    }

    /// Une fois : un départ refusé peut aussi appeler la fin de la session.
    private func terminer(_ issue: Result<URL, any Error>) {
        let suite = self.suite
        self.suite = nil
        session = nil
        suite?.resume(with: issue)
    }

    /// Une erreur d'iOS ramenée à `ErreurPasskey`. La personne ferme la page : rien à dire.
    /// 🔴 Une association pas encore lue (juste après l'installation) arrive sous le MÊME code,
    /// avec sa raison : celle-là se dit, et se réessaie.
    nonisolated static func erreur(_ erreur: (any Error)?) -> ErreurPasskey {
        guard let session = erreur as? ASWebAuthenticationSessionError, session.code == .canceledLogin else {
            return .impossible
        }
        return session.errorUserInfo[NSLocalizedFailureReasonErrorKey] == nil ? .annulee : .impossible
    }
}

extension NavigateurSysteme: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { .auPremierPlan }
}

extension ASPresentationAnchor {
    /// La fenêtre au premier plan : les feuilles d'authentification d'iOS s'y posent.
    @MainActor static var auPremierPlan: ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return active?.keyWindow ?? active?.windows.first ?? ASPresentationAnchor()
    }
}
