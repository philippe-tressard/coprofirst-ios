// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import AuthenticationServices
import UIKit

/// Le geste de l'appareil : présenter une passkey au défi reçu. Le service réel en tient
/// un (`PresentateurSysteme`) ; un test en pose un autre, sans feuille du système.
protocol PresentateurPasskey: Sendable {
    @MainActor func presenter(_ defi: DefiDeConnexion) async throws -> AssertionPasskey
}

/// La feuille d'iOS (`ASAuthorizationController`) : les passkeys de plate-forme que
/// l'appareil garde pour ce domaine — le trousseau iCloud, celles créées sur le site
/// depuis Safari comprises. iOS ne la présente que pour un domaine que les droits de
/// l'app déclarent (`webcredentials:`, `PasskeysDeLApp.domaines`) ET dont
/// l'`apple-app-site-association` déclare l'app (coprofirst#3904).
@MainActor
final class PresentateurSysteme: NSObject, PresentateurPasskey {
    private var suite: CheckedContinuation<AssertionPasskey, any Error>?
    /// Gardé le temps de la cérémonie : le contrôleur ne se retient pas lui-même.
    private var controleur: ASAuthorizationController?

    /// Créé avec le service, hors de l'acteur principal : rien n'y est encore touché.
    nonisolated override init() { super.init() }

    func presenter(_ defi: DefiDeConnexion) async throws -> AssertionPasskey {
        // Une cérémonie à la fois : un second toucher ne relance rien.
        guard suite == nil else { throw ErreurPasskey.annulee }
        let fournisseur = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: defi.rpId)
        let demande = fournisseur.createCredentialAssertionRequest(challenge: defi.defi)
        // La personne est vérifiée (visage, empreinte ou code), comme l'exige le serveur.
        demande.userVerificationPreference = .required
        let controleur = ASAuthorizationController(authorizationRequests: [demande])
        controleur.delegate = self
        controleur.presentationContextProvider = self
        self.controleur = controleur
        return try await withCheckedThrowingContinuation { suite in
            self.suite = suite
            controleur.performRequests()
        }
    }

    private func terminer(_ issue: Result<AssertionPasskey, any Error>) {
        let suite = self.suite
        self.suite = nil
        controleur = nil
        suite?.resume(with: issue)
    }

    /// Une erreur d'iOS ramenée à `ErreurPasskey` : une annulation ne se dit pas.
    nonisolated static func erreur(_ erreur: any Error) -> ErreurPasskey {
        guard let code = (erreur as? ASAuthorizationError)?.code else { return .impossible }
        return code == .canceled ? .annulee : .impossible
    }
}

extension PresentateurSysteme: ASAuthorizationControllerDelegate {
    func authorizationController(
        controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let signee = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion else {
            return terminer(.failure(ErreurPasskey.impossible))
        }
        terminer(
            .success(
                AssertionPasskey(
                    identifiant: signee.credentialID, clientDataJSON: signee.rawClientDataJSON,
                    authenticatorData: signee.rawAuthenticatorData, signature: signee.signature,
                    userHandle: signee.userID)))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        terminer(.failure(Self.erreur(error)))
    }
}

extension PresentateurSysteme: ASAuthorizationControllerPresentationContextProviding {
    /// La fenêtre au premier plan : la feuille d'iOS s'y pose.
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return active?.keyWindow ?? active?.windows.first ?? ASPresentationAnchor()
    }
}
