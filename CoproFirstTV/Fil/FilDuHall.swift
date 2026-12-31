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

/// Un élément du Fil du compte.
struct ElementDuHall: Identifiable, Hashable, Sendable {
    /// `type:id`, comme le Fil de l'iPhone (`ElementDuFil.id`).
    let id: String
    /// La rubrique (`type`) : son libellé, sa teinte et son pictogramme (`NaturesDuFil`, généré).
    let type: String
    let registre: RegistreDuFil
    let titre: String
    /// Le détail servi, en HTML assaini ou en texte : `TexteDuSite.apercu` sur la tuile,
    /// `TexteRiche` à la lecture d'une tuile ouverte (#582).
    let detail: String?
    /// Ce qui vient d'arriver au dossier, servi (« Nouveau ticket », « Réponse du CS ») : dit devant
    /// son texte sur la tuile, sous son titre à la lecture (#928) ; `nil` hors dossier.
    var evenement: String?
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
    /// Sa description servie (HTML assaini), lue à l'ouverture de la tuile (#582).
    var detail: String?
    /// Sa clôture servie, dite dans le menu Communauté (#582) ; `nil`, il reste ouvert.
    var clotureLe: Date?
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
    var photos: [String]
    let lien: String
    var auteur: String?
    var detail: String?
}

/// La communauté que le compte voit : les sondages ouverts, les idées à soutenir, les petites
/// annonces en cours, chacun dans son ordre (`CompositionDuCompte`) — le menu Communauté les liste
/// (#582). La tête de chaque liste est à la une de l'Accueil : une tuile est absente quand sa
/// liste est vide.
struct CommunauteDuHall: Hashable, Sendable {
    var sondages: [SondageALaUne] = []
    var idees: [IdeeALaUne] = []
    var annonces: [AnnonceALaUne] = []

    var sondage: SondageALaUne? { sondages.first }
    var idee: IdeeALaUne? { idees.first }
    var annonce: AnnonceALaUne? { annonces.first }

    var estVide: Bool { sondages.isEmpty && idees.isEmpty && annonces.isEmpty }

    static let vide = CommunauteDuHall()
}

/// D'où vient une photo : un élément du Fil, ou une petite annonce.
enum SourcePhoto: Hashable, Sendable {
    case element(String)
    case annonce(Int)
}

/// Une lecture : la cloche, les éléments dans l'ordre servi, et la communauté.
struct FilDuHall: Hashable, Sendable {
    /// Les alertes de la cloche, lues ou non, dans l'ordre servi (`NotificationRecue`, le modèle de
    /// l'iPhone et de la montre) : le menu Alertes les liste toutes (#582). La TV les montre sans
    /// pouvoir les marquer lues — la portée « tv » refuse toute écriture : elles le sont quand on
    /// les lit sur l'iPhone ou le site.
    var cloche: [NotificationRecue] = []
    var elements: [ElementDuHall] = []
    var communaute: CommunauteDuHall = .vide

    static let vide = FilDuHall()

    /// Celles qui attendent d'être lues : la tuile de l'Accueil.
    var alertes: [NotificationRecue] { cloche.filter { !$0.lue } }

    /// Les éléments d'un registre, dans l'ordre servi.
    func du(_ registre: RegistreDuFil) -> [ElementDuHall] { elements.filter { $0.registre == registre } }

    var estVide: Bool {
        cloche.isEmpty && elements.isEmpty && communaute.estVide
    }
}
