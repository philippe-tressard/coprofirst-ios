// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// La vitrine lit le contenu de coprofirst.fr (#51) : une seule source pour le site et
/// l'app, dans la langue de l'interface (#592). Par langue : la dernière lecture gardée en
/// cache, à défaut la copie embarquée (`ContenuEmbarque`, générée) ; puis une lecture du site,
/// une fois par lancement réussie, qui remplace l'une et l'autre si elle donne des pages
/// complètes, dans cette langue.
///
/// La langue change sans que le processus s'arrête (Profil › Langue) : la racine se reconstruit,
/// `pages` se relit dans la nouvelle langue et l'accueil relance `actualiser()` pour elle.
///
/// Ce n'est pas l'API de CoproFirst (client généré) : un fichier statique du site, lu
/// sans cookie ni jeton (session éphémère), dont l'app n'affiche que le texte.
@MainActor @Observable
final class Vitrine {
    /// Lire une adresse : `URLSession` en vrai, un double dans les tests.
    typealias Lecteur = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// L'adresse du contenu dans `langue` : une adresse que l'app porte, jamais lue du réseau.
    nonisolated static func adresse(_ langue: Langue) -> URL? {
        switch langue {
        case .fr: URL(string: "https://coprofirst.fr/contenu.json")
        case .en: URL(string: "https://coprofirst.fr/en/contenu.json")
        }
    }

    /// Le nom du cache de `langue` : le français garde celui d'avant (#592), déjà sur les appareils.
    nonisolated static func nomDuCache(_ langue: Langue) -> String {
        switch langue {
        case .fr: "contenu-vitrine.json"
        case .en: "contenu-vitrine-en.json"
        }
    }

    /// Au-delà, ce n'est pas le contenu de l'accueil (16 Ko le 08/11/2026).
    nonisolated static let tailleMax = 1_000_000

    /// Les pages lues (cache, puis site), par langue ; à défaut, la copie embarquée.
    private(set) var lues: [Langue: PagesVitrine]
    @ObservationIgnored private let lecteur: Lecteur?
    @ObservationIgnored private let caches: [Langue: URL]
    @ObservationIgnored private var reussies: Set<Langue> = []

    /// `lecteur` nil : aucune lecture du réseau (API simulée, tests) ; une langue sans cache :
    /// ni lecture ni écriture de cache pour elle.
    init(lecteur: Lecteur?, caches: [Langue: URL]) {
        self.lecteur = lecteur
        self.caches = caches
        var lues: [Langue: PagesVitrine] = [:]
        for (langue, cache) in caches {
            lues[langue] = (try? Data(contentsOf: cache)).flatMap { PagesVitrine.lire($0, langue: langue) }
        }
        self.lues = lues
    }

    /// La vitrine de l'app : le site, en session éphémère, et un cache par langue sur l'appareil.
    static func enLigne() -> Vitrine {
        let session = URLSession(configuration: .ephemeral)
        let dossier = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        var caches: [Langue: URL] = [:]
        for langue in Langue.allCases { caches[langue] = dossier?.appendingPathComponent(nomDuCache(langue)) }
        return Vitrine(lecteur: { try await session.data(for: $0) }, caches: caches)
    }

    /// Les pages dans la langue de l'interface.
    var pages: PagesVitrine { pages(Langue.courante) }

    func pages(_ langue: Langue) -> PagesVitrine { lues[langue] ?? Self.embarquee(langue) }

    /// Ce que `ContenuVitrineTests` garantit lisible et complet, dans chaque langue.
    nonisolated static func embarquee(_ langue: Langue) -> PagesVitrine {
        guard let pages = embarquees[langue] else {
            preconditionFailure(
                "copie embarquée de contenu.json illisible — ContenuVitrineTests la refuse")  // langue : développeur
        }
        return pages
    }

    nonisolated private static let embarquees: [Langue: PagesVitrine] = {
        var pages: [Langue: PagesVitrine] = [:]
        for langue in Langue.allCases {
            pages[langue] = PagesVitrine.lire(Data(ContenuEmbarque.json(langue).utf8), langue: langue)
        }
        return pages
    }()

    /// Lit le site dans `langue` (celle de l'interface), si ce lancement ne l'a pas déjà fait avec
    /// succès pour elle. Un échec (hors ligne, réponse refusée, contenu incomplet ou d'une autre
    /// langue) ne change rien à l'écran.
    func actualiser(_ langue: Langue = Langue.courante) async {
        guard !reussies.contains(langue), let lecteur, let adresse = Self.adresse(langue) else { return }
        let requete = URLRequest(url: adresse, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let reponse = try? await lecteur(requete),
            (reponse.1 as? HTTPURLResponse)?.statusCode == 200, reponse.0.count <= Self.tailleMax,
            let lus = PagesVitrine.lire(reponse.0, langue: langue)
        else { return }
        reussies.insert(langue)
        if lus != lues[langue] { lues[langue] = lus }
        if let cache = caches[langue] { try? reponse.0.write(to: cache, options: .atomic) }
    }
}
