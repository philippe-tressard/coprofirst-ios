// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que la TV du compte lit (#443, maquette 5.2 de #429), avec son jeton de portée « tv »
/// (coprofirst#3182) : les routes de lecture du compte, telles que l'iPhone les lit — la cloche,
/// le Fil avec son registre servi, la Communauté —, composées en une grille
/// (`CompositionDuCompte`). Tout ce que le compte voit, auteurs et documents compris.
protocol ServiceFilDuHall: ServiceEcranTV {
    /// Les trois zones, en une lecture.
    func fil(_ adresse: URL, jeton: JetonMasque) async throws -> FilDuHall
    /// Une photo servie (`/uploads/…`), avec le jeton.
    func photo(_ chemin: String, _ adresse: URL, jeton: JetonMasque) async throws -> Data
}

extension ServiceEcranTV {
    /// Le Fil, si ce service le sert ; l'écran ne le lit qu'avec un jeton de portée « tv »
    /// (`MemoireEcran.Appairage.portee`) — sinon, les affiches de l'écran de hall.
    var filDuHall: (any ServiceFilDuHall)? { self as? any ServiceFilDuHall }
}

/// La portée du jeton que la TV a reçu (`JetonEcran.portee`, contrat 2.18.0, au-dessus du
/// plancher). Absente — une installation antérieure, un appairage gardé avant #443 — : `ecran`,
/// l'écran de hall et ses affiches.
enum PorteeAppareil: String, Codable, Hashable, Sendable {
    case ecran, tv
}

/// Le registre d'un élément, SERVI par le serveur à la règle du site (`front/src/lib/flux.ts`,
/// « les trois registres du fil ») : un élément urgent et épinglé n'est qu'urgent. L'écran le
/// lit, il ne le recompose jamais — ni des badges, ni de l'état.
enum RegistreDuFil: String, Hashable, Sendable {
    case urgent, epingle, fil
}

/// Un élément du Fil du compte.
struct ElementDuHall: Identifiable, Hashable, Sendable {
    /// `type:id`, comme le Fil de l'iPhone (`ElementDuFil.id`).
    let id: String
    /// La rubrique (`type`) : son libellé, sa teinte et son pictogramme (`NaturesDuFil`, généré).
    let type: String
    let registre: RegistreDuFil
    let titre: String
    /// Le détail servi, en HTML assaini ou en texte : `TexteDuSite.apercu` sur la tuile,
    /// `TexteRiche` dans la mise en avant.
    let detail: String?
    let date: Date
    /// Le délai servi (`meta.affaire.echeance.libelle` : « J-2 », « Jour J »), tel quel.
    let echeance: String?
    /// Le lieu servi ; `nil` pour le périmètre par défaut.
    let lieu: String?
    /// Ses photos servies (`meta.photos_urls`), lues avec le jeton.
    let photos: [String]
    /// Le chemin de l'élément sur le site : son QR code.
    let lien: String

    var nature: NatureDuFil { NaturesDuFil.parType[type] ?? .inconnue }
}

/// Le sondage à la une : la question et le nombre de votants, jamais les votes d'une personne.
struct SondageALaUne: Hashable, Sendable {
    let id: Int
    let question: String
    let votants: Int
    let lien: String
    /// Sa description servie (HTML assaini), lue dans la mise en avant.
    var detail: String?
}

/// L'idée à la une (la plus soutenue, choisie par le serveur).
struct IdeeALaUne: Hashable, Sendable {
    let id: Int
    let titre: String
    let soutiens: Int
    let lien: String
    var detail: String?
}

/// La petite annonce à la une, avec son auteur tel que le serveur l'affiche.
struct AnnonceALaUne: Hashable, Sendable {
    let id: Int
    let titre: String
    /// En centimes ; `nil` pour un don ou une recherche.
    let prixCentimes: Int?
    let negociable: Bool
    let photos: [String]
    let lien: String
    var auteur: String?
    var detail: String?
}

/// La communauté à la une : chaque tuile est absente quand le serveur n'a rien à y mettre.
struct CommunauteDuHall: Hashable, Sendable {
    var sondage: SondageALaUne?
    var idee: IdeeALaUne?
    var annonce: AnnonceALaUne?

    static let vide = CommunauteDuHall()
}

/// D'où vient une photo : un élément du Fil, ou la petite annonce à la une.
enum SourcePhoto: Hashable, Sendable {
    case element(String)
    case annonce(Int)
}

/// Une lecture : les alertes non lues, les éléments dans l'ordre servi, et la communauté.
struct FilDuHall: Hashable, Sendable {
    /// Les alertes de la cloche qui attendent d'être lues, dans l'ordre servi (`NotificationRecue`,
    /// le modèle de l'iPhone et de la montre). La TV les montre sans pouvoir les marquer lues — la
    /// portée « tv » refuse toute écriture : elles partent quand on les lit sur l'iPhone ou le site.
    var alertes: [NotificationRecue] = []
    var elements: [ElementDuHall] = []
    var communaute: CommunauteDuHall = .vide

    static let vide = FilDuHall()

    /// Les éléments d'un registre, dans l'ordre servi.
    func du(_ registre: RegistreDuFil) -> [ElementDuHall] { elements.filter { $0.registre == registre } }

    var estVide: Bool {
        alertes.isEmpty && elements.isEmpty
            && communaute.sondage == nil && communaute.idee == nil && communaute.annonce == nil
    }
}
