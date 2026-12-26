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
    /// La règle RÉELLE, la résidence simulée inscrite aux droits — sauf `-passkey-par-navigateur`.
    func voieDeLaPasskey(_ installation: Installation) -> VoiePasskey {
        guard passkeySimulee != nil else { return .aucune }
        return PasskeysDeLApp.voie(installation, domaines: passkeyParNavigateur ? [] : [installation.hote])
    }

    func connecterParPasskey(_ installation: Installation) async throws -> String? {
        guard voieDeLaPasskey(installation) == .native else { throw ErreurPasskey.impossible }
        return try await presenterLaPasskey(installation)
    }

    func connecterParLeNavigateur(_ hote: HoteConfirme) async throws -> CompteEntre {
        guard voieDeLaPasskey(hote.installation) == .navigateur else { throw ErreurPasskey.impossible }
        return CompteEntre(email: try await presenterLaPasskey(hote.installation))
    }

    /// Ce que la personne fait de la feuille d'iOS, ou de la page du navigateur.
    private func presenterLaPasskey(_ installation: Installation) async throws -> String {
        try await Task.sleep(for: .milliseconds(300))
        switch passkeySimulee {
        case nil: throw ErreurPasskey.impossible
        case .annulee: throw ErreurPasskey.annulee
        case .refusee: throw ErreurService.refus(.init(phrase: "Passkey non reconnue."))
        case .reussie:
            ouvrirSession(installation)
            return "admin@example.com"
        }
    }
}

/// La passkey à enregistrer simulée (#742) : le compte servi est celui de la fixture, relu par
/// le MÊME branchement que le service réel (`FixturesCompte.lu`).
extension ServiceSimule {
    /// `-compte passkey-a-enregistrer` : un administrateur inscrit depuis v4.17.0, sans passkey.
    func exigerLaPasskey() {
        profilSimule.roles.append("admin")
        profilSimule.passkeyAEnregistrer = FixturesCompte.lu(FixturesCompte.sansPasskey)?.passkeyAEnregistrer
    }

    /// La passkey enregistrée sur le site simulé : le compte relu ne porte plus le drapeau.
    func enregistrerLaPasskeySurLeSite() {
        profilSimule.passkeyAEnregistrer = FixturesCompte.lu(FixturesCompte.avecPasskey)?.passkeyAEnregistrer
    }
}
#endif
