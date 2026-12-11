// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Qui regarde la Communauté (GET /auth/me) : ce qui ouvre les onglets et les gestes.
struct MoiCommunaute: Hashable, Sendable {
    let id: Int
    let statut: String
    let roles: [String]
    /// La CONCLUSION du serveur (`motif_de_refus`, `utils/communaute.py`) : rempli
    /// quand la Communauté est fermée à ce compte — profil de gestionnaire (l'Avis
    /// reste ouvert) ou suspension (tout est fermé). L'app ne recalcule pas la règle.
    let motifRefus: String?
    /// `est_moderateur` servi (contrat 1.25.0, #136) ; `nil` non servi.
    var estModerateur: Bool?

    /// Ce que le compte est, pour juger des onglets — la règle GÉNÉRÉE du site ; modérer,
    /// tel que le serveur le sert.
    var droits: DroitsOnglet { DroitsOnglet(roles: roles, role: nil, statut: statut, estModerateur: estModerateur) }
}

/// Les rubriques de la page `communaute`. Leurs identifiants sont ceux du site ;
/// libellés et réserves viennent de la table GÉNÉRÉE (`OngletsDuSite`, #30).
enum OngletCommunaute: String, CaseIterable, Identifiable {
    case sondages, idees, annonces, avis

    static let page = CheminDuSite.pageCommunaute  // nommée une fois (#454)
    var id: String { rawValue }

    /// Les descriptifs du site, relus (`DescriptifsRelus`, #441) : comme sous la barre des autres
    /// pages à onglets (`CadreAOnglets`), en tête de chaque rubrique (`DescriptifDeRubrique`).
    static var descriptifs: [String: String] {
        DescriptifsRelus.affiches(TablesCommunaute.descriptifs, page: "communaute")
    }

    /// Le libellé du site ; l'identifiant à défaut, pour qu'un manque se voie.
    var libelle: String {
        OngletsDuSite.parPage[Self.page]?.first { $0.id == rawValue }?.libelle ?? rawValue
    }

    /// Les rubriques qu'un compte ouvre, dans l'ordre du site (`ongletsOuverts`).
    static func ouverts(_ droits: DroitsOnglet) -> [OngletCommunaute] {
        OngletsDuSite.ouverts(page: page, droits: droits).compactMap { OngletCommunaute(rawValue: $0.id) }
    }
}

/// Un avis sur l'application (`AvisRead`, typé dans le contrat).
struct AvisResident: Hashable, Sendable, Identifiable {
    let id: Int
    let note: Int
    let titre: String
    let description: String
    let auteurNom: String?
    let auteurRole: String?
    let estAuteur: Bool
    let reponse: String?
    let reponseLe: Date?
    let remarque: String?
    let consentement: Bool?
    var archivee: Bool
    let restaurable: Bool
    let luDeTous: Bool
    let retenu: Bool
    let creeLe: Date
}

/// GET /avis : les avis, et ce que le serveur dit de celui qui regarde.
struct ListeAvis: Hashable, Sendable {
    var avis: [AvisResident]
    /// Celui qui GÈRE le site (réponses, export) — servi par l'API.
    let gestionnaire: Bool
    let monAvisId: Int?
}

/// Ce qu'on saisit pour une annonce (POST /annonces).
struct SaisieAnnonce: Hashable, Sendable {
    var titre = ""
    var description = ""
    var type = "vente"
    var categorie = "divers"
    var prix: Double?
    var negociable = false
    var coordonneesVisibles = true
}

/// Ce qu'on saisit pour un avis (POST /avis, PATCH /avis/{id}).
struct SaisieAvis: Hashable, Sendable {
    var note = 0
    var titre = ""
    var description = ""
    var remarque = ""
    var consentement: Bool?
}

/// Le fil où l'on répond, et le contenu qu'on signale.
enum CibleCommunaute: Hashable, Sendable {
    case idee(Int)
    case annonce(Int)
    case reponse(Int)

    /// Ce que POST /signalements reçoit (`ServiceSignalements`, commun).
    var signalement: CibleSignalement {
        switch self {
        case .idee(let id): CibleSignalement(type: "idee", id: id)
        case .annonce(let id): CibleSignalement(type: "annonce", id: id)
        case .reponse(let id): CibleSignalement(type: "reponse", id: id)
        }
    }

    var id: Int {
        switch self {
        case .idee(let id), .annonce(let id), .reponse(let id): id
        }
    }
}

/// Un statut : son code, son libellé, sa pastille `badge-*`.
struct EntreeStatut {
    let code: String
    let libelle: String
    let pastille: String
}

/// Les règles de la Communauté que le contrat ne sert pas — tables GÉNÉRÉES
/// (`Genere/TablesCommunaute.swift`, `scripts/generer.py`).
enum RegleCommunaute {
    static let noteRemarque = TablesCommunaute.noteRemarque
    static let notePubliable = TablesCommunaute.notePubliable
    // Des libellés affichés, relus dans la langue appliquée à chaque lecture (#540).
    static var statutsIdee: [EntreeStatut] { TablesCommunaute.statutsIdee }
    static var typesAnnonce: [(code: String, libelle: String)] { TablesCommunaute.typesAnnonce }
    static var categoriesAnnonce: [(code: String, libelle: String)] { TablesCommunaute.categoriesAnnonce }
    static var trisAnnonce: [(code: String, libelle: String)] { TablesCommunaute.trisAnnonce }
    static var statutsAnnonce: [EntreeStatut] { TablesCommunaute.statutsAnnonce }

    /// Sous le seuil du serveur, l'avis dit ce qui a manqué.
    static func demandeRemarque(_ note: Int) -> Bool { (TablesCommunaute.noteMin..<noteRemarque).contains(note) }
    /// À partir de l'autre seuil, l'auteur dit s'il accepte la diffusion.
    static func demandeConsentement(_ note: Int) -> Bool { note >= notePubliable }
    /// Une note valable pour le serveur.
    static func noteValable(_ note: Int) -> Bool {
        (TablesCommunaute.noteMin...TablesCommunaute.noteMax).contains(note)
    }

    /// Un code inconnu se lit tel quel, en gris : un libellé manquant doit se voir.
    /// Le libellé de `code`, sinon la phrase de repli (#449) : jamais le code servi.
    static func libelle(_ code: String, dans table: [(code: String, libelle: String)], repli: String) -> String {
        table.first { $0.code == code }?.libelle ?? repli
    }

    static func typeAnnonce(_ code: String) -> String { libelle(code, dans: typesAnnonce, repli: ReplisServis.type) }

    static func categorieAnnonce(_ code: String) -> String {
        libelle(code, dans: categoriesAnnonce, repli: ReplisServis.categorie)
    }
}
