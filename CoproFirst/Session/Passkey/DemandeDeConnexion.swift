// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import CryptoKit
import Foundation

/// L'adresse où le navigateur rend la main à l'app : la même pour toutes les installations,
/// constante du serveur (`remise_app.RETOUR`). iOS ne la livre qu'à l'app associée à ce
/// domaine (`webcredentials:` des droits) — un schéma propre, lui, se déclare par n'importe
/// quelle app (spec `connexion-app-par-navigateur` de coprofirst, §3).
enum RetourDeConnexion {
    static let hote = "coprofirst.fr"
    static let chemin = "/app/retour"
}

/// UNE demande de connexion par le navigateur (#804, coprofirst#3905) : le secret que l'app
/// garde (PKCE, RFC 7636), ce qu'elle en montre, et ce qu'elle exige du retour.
///
/// Elle vit le temps d'un appel, en mémoire seule : fermée, revenue ou trop vieille, elle est
/// oubliée. Le secret est un `JetonMasque` : ni journal, ni `dump` ne le disent.
struct DemandeDeConnexion: Sendable {
    /// Le secret, que seul l'échange envoie, et à cette installation seulement.
    let verificateur: JetonMasque
    /// Rendu tel quel par la page : l'app y reconnaît SA demande.
    let etat: String
    /// L'origine ouverte, que `iss` doit redire à la lettre.
    let emetteur: String
    /// La page à ouvrir : la demande est dans le FRAGMENT, qui ne part ni au serveur, ni dans
    /// un journal.
    let adresse: URL
    private let echeance: ContinuousClock.Instant

    /// Au-delà, un retour ne vaut plus rien.
    static let duree: Duration = .seconds(5 * 60)

    init(_ installation: URL, maintenant: ContinuousClock.Instant = .now) {
        let secret = Self.alea()
        verificateur = JetonMasque(secret)
        etat = Self.alea()
        emetteur = "https://" + AdresseInstallation.enSaisie(installation)
        echeance = maintenant + Self.duree
        let page = CheminDuSite.adresse(chemin: CheminDuSite.connexionApp, sur: installation)
        // Du base64url et rien d'autre : aucun caractère à échapper.
        adresse = URL(string: "\(page.absoluteString)#defi=\(Self.condense(secret))&state=\(etat)") ?? page
    }

    /// Le code du retour — ou un refus, AVANT que rien ne parte : une autre demande, une autre
    /// installation (`iss`, RFC 9207), ou une demande trop vieille.
    func code(dans retour: URL, maintenant: ContinuousClock.Instant = .now) throws -> JetonMasque {
        guard maintenant < echeance else { throw ErreurPasskey.expiree }
        guard let champs = Self.champs(retour), champs["state"] == etat, champs["iss"] == emetteur,
            let code = champs["code"], !code.isEmpty
        else { throw ErreurPasskey.retourRefuse }
        return JetonMasque(code)
    }

    /// Le condensé S256 du secret, celui que la page enregistre avec son défi.
    static func condense(_ secret: String) -> String {
        Base64URL.encoder(Data(SHA256.hash(data: Data(secret.utf8))))
    }

    /// 32 octets du générateur du système (sûr pour un secret), en base64url : 43 caractères.
    private static func alea() -> String {
        var generateur = SystemRandomNumberGenerator()
        return Base64URL.encoder(Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generateur) }))
    }

    /// Les champs du fragment, écrits par `URLSearchParams` ; `nil` s'il manque, se lit mal ou
    /// dit deux fois le même champ.
    private static func champs(_ retour: URL) -> [String: String]? {
        guard let fragment = retour.fragment(percentEncoded: true) else { return nil }
        var lus: [String: String] = [:]
        for paire in fragment.split(separator: "&") {
            let morceaux = paire.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard morceaux.count == 2, let valeur = String(morceaux[1]).removingPercentEncoding,
                lus.updateValue(valeur, forKey: String(morceaux[0])) == nil
            else { return nil }
        }
        return lus
    }
}
