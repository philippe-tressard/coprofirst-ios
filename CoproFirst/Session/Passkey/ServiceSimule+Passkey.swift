// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Ce que fait l'appareil simulé de la feuille des passkeys (#725).
enum IssuePasskeySimulee: String, Sendable {
    /// Une passkey présentée et reconnue : la session s'ouvre.
    case reussie
    /// La feuille fermée : rien ne change à l'écran.
    case annulee
    /// Une passkey présentée que le serveur ne reconnaît pas.
    case refusee
}

/// La connexion par passkey simulée : sans feuille du système ni requête, à la forme du
/// service réel — la même porte de version, les mêmes erreurs.
extension ServiceSimule {
    func passkeysOffertes(_ installation: Installation) -> Bool {
        installation.sert(.passkeys) && passkeySimulee != nil
    }

    func connecterParPasskey(_ installation: Installation) async throws -> String? {
        guard passkeysOffertes(installation), let issue = passkeySimulee else { throw ErreurPasskey.impossible }
        try await Task.sleep(for: .milliseconds(300))
        switch issue {
        case .annulee: throw ErreurPasskey.annulee
        case .refusee: throw ErreurService.refus(.init(phrase: "Passkey non reconnue."))
        case .reussie:
            ouvrirSession(installation)
            return "admin@example.com"
        }
    }
}
#endif
