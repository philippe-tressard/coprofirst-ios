// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Une passkey, ou un compte Google ou Apple lié : ce qui ouvre le compte sans son mot de passe
/// (#868, `RevueMoyensDEntree.svelte`). `nom` est servi.
struct MoyenDEntree: Identifiable, Hashable, Sendable {
    enum Genre: String, Sendable { case passkey, identite }

    let genre: Genre
    let numero: Int
    let nom: String
    let utiliseLe: Date?

    /// Une passkey et un compte lié peuvent porter le même numéro : la clé dit les deux.
    var id: String { "\(genre.rawValue)-\(numero)" }
}

extension MoyenDEntree {
    init(_ lue: Components.Schemas.PasskeyLue) {
        self.init(genre: .passkey, numero: lue.id, nom: lue.nom, utiliseLe: lue.utiliseeLe)
    }

    init(_ lue: Components.Schemas.IdentiteLue) {
        self.init(genre: .identite, numero: lue.id, nom: lue.nom, utiliseLe: lue.utiliseeLe)
    }
}

protocol ServiceMoyensDEntree: Sendable {
    /// Les passkeys, puis les comptes liés. Les deux ou rien : le serveur refuse une réponse partielle.
    func moyensDEntree(_ installation: Installation) async throws -> [MoyenDEntree]
    /// Une réponse par moyen ; ce qui est retiré ferme les autres sessions. Le compte relu revient.
    func repondreAuxMoyens(
        motDePasse: String, garder: [MoyenDEntree], retirer: [MoyenDEntree], dans installation: Installation
    ) async throws -> ProfilResidence
}

extension ServiceCoproFirst {
    var moyens: (any ServiceMoyensDEntree)? { self as? any ServiceMoyensDEntree }
}

/// Les mots du site.
enum TextesMoyens {
    static var titre: String { Langue.texte("Ce qui ouvre votre compte") }
    static var aide: String {
        Langue.texte(
            """
            Votre mot de passe a été réinitialisé. Voici ce qui ouvre encore votre compte sans lui : gardez ce que \
            vous reconnaissez, retirez le reste.
            """)
    }
    static var consequence: String {
        Langue.texte(
            """
            Retirer une ligne déconnecte vos autres appareils ; vos TV et montres devront être appairées de \
            nouveau.
            """)
    }
    static var garder: String { Langue.texte("Garder") }
    static var retirer: String { Langue.texte("Retirer") }
    static var motDePasse: String { Langue.texte("Votre nouveau mot de passe") }
    static var enregistrees: String { Langue.texte("Vos réponses sont enregistrées.") }

    static func titre(_ moyen: MoyenDEntree) -> String {
        moyen.genre == .passkey
            ? Langue.texte("Passkey « \(moyen.nom) »") : Langue.texte("Compte \(moyen.nom)")
    }

    static func usage(_ moyen: MoyenDEntree) -> String {
        if let date = moyen.utiliseLe {
            return Langue.texte("Dernière connexion : \(FormatsDuSite.dateHeure(date))")
        }
        return moyen.genre == .passkey ? Langue.texte("Pas encore utilisée") : Langue.texte("Pas encore utilisé")
    }
}
