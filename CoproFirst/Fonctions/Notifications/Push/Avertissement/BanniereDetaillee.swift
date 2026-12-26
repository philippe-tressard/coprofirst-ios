// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime
import UserNotifications

/// La bannière détaillée d'une alerte ⚡ (#809) : le titre, les pastilles, puis le texte — lus par
/// l'appareil lui-même, application fermée. Apple ne reçoit que la phrase neutre et l'abonnement.
///
/// Compilée par l'app (ses tests) et par l'extension `CoproFirstAvertissement`, qui l'affiche.
struct BanniereDetaillee: Hashable, Sendable {
    let notification: Int
    let titre: String
    let pastilles: [String]
    let texte: String
    /// Le chemin du site de ce dont elle parle, que l'app ouvre au toucher.
    let lien: String?

    /// L'attente la plus longue : iOS n'en laisse qu'une trentaine de secondes, et une alerte
    /// urgente ne se retient pas pour un réseau lent.
    static let delai: TimeInterval = 8

    /// Lue par le jeton de lecture. `nil` : jeton refusé ou échu, plus d'alerte récente, réseau
    /// absent — la notification garde alors sa phrase neutre.
    static func lire(
        _ fiche: FicheDAvertissement, transport: (any ClientTransport)? = nil
    ) async -> BanniereDetaillee? {
        let porteur = [JetonAppareil(fiche.jeton)]
        let client =
            transport.map {
                ClientCoproFirst.client(installation: fiche.adresse, transport: $0, middlewares: porteur)
            } ?? ClientCoproFirst.client(installation: fiche.adresse, session: session, middlewares: porteur)
        guard case .ok(let ok)? = try? await client.getAppareilsAvertissement(), let lu = try? ok.body.json else {
            return nil
        }
        return BanniereDetaillee(lu)
    }

    /// Rien sur le disque, et aucun cookie : le jeton de lecture est seul présenté.
    private static var session: URLSession {
        let reglages = URLSessionConfiguration.ephemeral
        reglages.timeoutIntervalForRequest = delai
        reglages.timeoutIntervalForResource = delai
        reglages.httpCookieStorage = nil
        return URLSession(configuration: reglages)
    }
}

extension BanniereDetaillee {
    /// La seule lecture du type généré.
    init(_ lu: Components.Schemas.AvertissementLu) {
        self.init(
            notification: lu.notificationId, titre: lu.titre, pastilles: lu.etiquettes.map(\.texte),
            texte: lu.extrait, lien: lu.lien)
    }

    /// La catégorie des alertes : aperçus masqués, iOS affiche la phrase neutre à la place du texte
    /// (`DelegueApp` l'enregistre).
    static let categorie = "fr.coprofirst.app.avertissement"
    /// L'abonnement, posé par le relais : la seule clé de la charge, hors `aps` (spec push §5).
    static let cleAbonnement = "a"
    /// Posées ici, sur l'appareil : ce qu'ouvre le toucher, et l'alerte qu'il marque lue.
    static let cleLien = "lien"
    static let cleNotification = "notification"

    /// Le contenu reçu, complété du titre, des pastilles et du texte. Le son, le niveau d'urgence et
    /// l'abonnement restent ceux de la charge : l'extension ne fait rien sonner de plus.
    func habiller(_ recu: UNNotificationContent) -> UNNotificationContent {
        guard let contenu = recu.mutableCopy() as? UNMutableNotificationContent else { return recu }
        contenu.title = titre
        contenu.subtitle = pastilles.joined(separator: Separateur.point)
        contenu.body = texte
        contenu.categoryIdentifier = Self.categorie
        contenu.userInfo[Self.cleNotification] = notification
        if let lien { contenu.userInfo[Self.cleLien] = lien }
        return contenu
    }
}

/// Une notification se remet à iOS UNE fois : par la lecture, ou par la fin du temps accordé — la
/// première arrivée.
final class RemiseUnique: @unchecked Sendable {
    private let verrou = NSLock()
    private var remettre: ((UNNotificationContent) -> Void)?
    private let recu: UNNotificationContent

    init(_ recu: UNNotificationContent, _ remettre: @escaping (UNNotificationContent) -> Void) {
        self.recu = recu
        self.remettre = remettre
    }

    /// `nil` : le contenu reçu, tel quel.
    func faire(_ banniere: BanniereDetaillee?) {
        let geste = verrou.withLock {
            defer { remettre = nil }
            return remettre
        }
        geste?(banniere?.habiller(recu) ?? recu)
    }
}
