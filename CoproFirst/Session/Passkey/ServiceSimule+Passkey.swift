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

/// La passkey à enregistrer simulée (#742) : le compte servi est celui de la fixture, relu par
/// le MÊME branchement que le service réel (`PasskeyAEnregistrer.lu`).
extension ServiceSimule {
    /// `-compte passkey-a-enregistrer` : un administrateur inscrit depuis v4.17.0, sans passkey.
    func exigerLaPasskey() {
        profilSimule.roles.append("admin")
        profilSimule.passkeyAEnregistrer = PasskeyAEnregistrer.lu(corps: Data(FixturesCompte.sansPasskey.utf8))
    }

    /// La passkey enregistrée sur le site simulé : le compte relu ne porte plus le drapeau.
    func enregistrerLaPasskeySurLeSite() {
        profilSimule.passkeyAEnregistrer = PasskeyAEnregistrer.lu(corps: Data(FixturesCompte.avecPasskey.utf8))
    }
}
#endif
