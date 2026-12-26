// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La connexion par passkey, comme le site (coprofirst#3775, #725) : le serveur tire un
/// DÉFI (`POST /auth/passkeys/connexion/defi`), l'appareil le signe, l'app rapporte la
/// réponse (`POST /auth/passkeys/connexion`), qui ouvre la même session que le mot de passe.
///
/// Ce fichier ne porte que les deux formes échangées, sans réseau ni système : les octets
/// voyagent en base64url sans bourrage (`passkeys_defis.en_base64url` du serveur), la
/// réponse a la forme de `PublicKeyCredential.toJSON()` du navigateur (`enJson` du site).
enum Base64URL {
    static func encoder(_ octets: Data) -> String {
        octets.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// `nil` pour un texte qui n'est pas du base64url.
    static func decoder(_ texte: String) -> Data? {
        var base64 = texte.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}

/// Le défi d'une connexion, lu dans les options servies (`options_de_connexion`).
struct DefiDeConnexion: Equatable, Sendable {
    let defi: Data
    /// Le domaine de la passkey (RP ID) : l'hôte de l'installation, jamais un autre.
    let rpId: String

    /// Les options servies, relues (`Relecture`) : `challenge` et `rpId` suffisent, l'app
    /// exige d'office la vérification de la personne, comme le serveur.
    private struct Servies: Decodable {
        let challenge: String
        let rpId: String
    }

    /// 🔴 Un RP ID qui n'est pas l'hôte de l'installation est REFUSÉ avant que l'appareil ne
    /// signe : un serveur qui imiterait une résidence demanderait sinon la passkey d'une
    /// autre, que l'appareil connaît, et rejouerait la réponse signée chez elle.
    static func lu(json: Data, pour hote: String) throws -> DefiDeConnexion {
        guard let servies = try? Relecture.lire(Servies.self, json: json),
            let defi = Base64URL.decoder(servies.challenge), !defi.isEmpty
        else { throw ErreurPasskey.impossible }
        guard servies.rpId.lowercased() == hote.lowercased() else { throw ErreurPasskey.autreDomaine }
        return DefiDeConnexion(defi: defi, rpId: servies.rpId)
    }
}

/// Ce que l'appareil a signé (`ASAuthorizationPlatformPublicKeyCredentialAssertion`).
struct AssertionPasskey: Equatable, Sendable {
    let identifiant: Data
    let clientDataJSON: Data
    let authenticatorData: Data
    let signature: Data
    let userHandle: Data?

    private struct Reponse: Encodable {
        let clientDataJSON: String
        let authenticatorData: String
        let signature: String
        let userHandle: String?
    }

    private struct Presentee: Encodable {
        let id: String
        let rawId: String
        let type = "public-key"
        let authenticatorAttachment = "platform"
        let clientExtensionResults: [String: String] = [:]
        let response: Reponse
    }

    /// La réponse telle que le serveur l'attend dans `reponse` — la forme de `toJSON()`.
    func json() throws -> Data {
        let id = Base64URL.encoder(identifiant)
        let presentee = Presentee(
            id: id, rawId: id,
            response: Reponse(
                clientDataJSON: Base64URL.encoder(clientDataJSON),
                authenticatorData: Base64URL.encoder(authenticatorData),
                signature: Base64URL.encoder(signature), userHandle: userHandle.map(Base64URL.encoder)))
        return try JSONEncoder().encode(presentee)
    }
}

/// Ce qui empêche l'APPAREIL de présenter une passkey — un refus du serveur reste
/// une `ErreurService` (sa phrase : « Passkey non reconnue. »).
enum ErreurPasskey: Error, Equatable, Sendable {
    /// La personne a fermé la feuille, ou le délai a passé : rien à dire, comme le site.
    case annulee
    /// Le serveur demande la passkey d'un autre domaine que le sien.
    case autreDomaine
    /// L'appareil n'a rien pu présenter : domaine non associé à l'app, défi illisible.
    case impossible
    /// Le navigateur a rendu une réponse qui n'est pas celle de cette demande (#804).
    case retourRefuse
    /// La demande faite au navigateur a trop vieilli (#804).
    case expiree

    /// `nil` pour une annulation : l'écran reste tel qu'il était.
    var phrase: String? {
        switch self {
        case .annulee: nil
        case .autreDomaine: TextesPasskey.autreDomaine
        case .impossible: TextesPasskey.impossible
        case .retourRefuse: TextesPasskey.retourRefuse
        case .expiree: TextesPasskey.expiree
        }
    }
}

/// Les mots de la connexion par passkey — ceux du site quand il les a.
enum TextesPasskey {
    static var bouton: String { Langue.texte("Se connecter avec une passkey") }
    static var enCours: String { Langue.texte("Connexion…") }
    static var autreDomaine: String {
        Langue.texte("Cette résidence demande la passkey d'une autre adresse : la connexion est refusée.")
    }
    static var impossible: String {
        // swiftlint:disable:next line_length
        Langue.texte("Cet appareil n'a pas pu présenter de passkey pour cette résidence. Réessayez, ou connectez-vous sur le site.")
    }
    static var retourRefuse: String {
        Langue.texte("La réponse reçue ne vient pas de cette résidence : la connexion est refusée. Recommencez.")
    }
    static var expiree: String { Langue.texte("La demande a expiré. Recommencez la connexion.") }
    static var iosAMettreAJour: String {
        Langue.texte("Mettez à jour iOS pour vous connecter avec une passkey.")
    }
    static var residenceAMettreAJour: String {
        Langue.texte("Pour s'y connecter avec une passkey, cette résidence doit être mise à jour.")
    }
    static func autreNom(_ hote: String) -> String {
        Langue.texte("Les passkeys de cette résidence se présentent à son adresse principale, \(hote).")
    }
    static func passerA(_ hote: String) -> String { Langue.texte("Passer à \(hote)") }
}
