// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que l'onglet « Fiches » de l'Espace CS demande à une installation (#746, coprofirst#3780) :
/// la recherche à filtres, la fiche complète d'une personne, avec ou sans compte, et celle d'un lot. Les routes sont
/// au-dessus du plancher : l'écran ne les appelle que derrière `installation.sert(.fiches)`. Le
/// serveur les refuse à qui n'est pas du conseil (`require_cs_or_admin`).
protocol ServiceFiches: Sendable {
    /// GET /admin/fiches/recherche.
    func rechercherFiches(_ criteres: CriteresFiches, dans installation: Installation) async throws -> FichesTrouvees
    /// GET /admin/fiches/personnes/{compte_id}.
    func fichePersonne(_ compte: Int, dans installation: Installation) async throws -> FicheDePersonne
    /// GET /admin/fiches/lots/{lot_id}.
    func ficheLot(_ lot: Int, dans installation: Installation) async throws -> FicheDeLot
    /// GET /admin/fiches/sans-compte/{reference} (#765) : « introuvable » dès que la personne s'inscrit ou que
    /// son bail se termine.
    func ficheSansCompte(_ reference: String, dans installation: Installation) async throws -> FicheSansCompte
}

extension ContexteOnglet {
    var serviceFiches: (any ServiceFiches)? { service as? any ServiceFiches }
}

/// Une fiche à ouvrir : celle d'une personne (son compte), d'une personne sans compte (la référence de ce qui
/// la nomme, `bail-12` ou `fichier-34`, opaque ici — jamais son nom) ou d'un lot.
enum FicheAOuvrir: Hashable, Sendable {
    case personne(Int)
    case lot(Int)
    case sansCompte(String)

    /// Ce que dit `type` d'une ligne servie ; `nil` pour une fiche que l'app ne connaît pas.
    init?(type: String, id: Int) {
        switch type {
        case "personne": self = .personne(id)
        case "lot": self = .lot(id)
        default: return nil
        }
    }

    /// Ce que les tests touchent : « personne.21 », « lot.12 », « sans-compte.bail-8 ».
    var identifiant: String {
        switch self {
        case .personne(let id): "personne.\(id)"
        case .lot(let id): "lot.\(id)"
        case .sansCompte(let reference): "sans-compte.\(reference)"
        }
    }
}

/// Ce que cherche le conseil, tel que la route le prend : un filtre absent ne restreint rien.
struct CriteresFiches: Hashable, Sendable {
    typealias Objet = Operations.GetAdminFichesRecherche.Input.Query.ObjetPayload

    var objet = Objet.personnes
    /// Le numéro du bâtiment et celui de l'étage, à la valeur que `filtres` a servie.
    var batiment: String?
    var etage: String?
    var nature: String?
    var lien: Components.Schemas.TypeLien?
    var bail: Bool?
    var badge: Bool?
    var aVerifier = false

    var filtres: Bool { self != CriteresFiches(objet: objet) }

    /// « Tout effacer » : les filtres seuls, on cherche toujours la même chose.
    mutating func effacer() { self = CriteresFiches(objet: objet) }
}

/// Une valeur d'un filtre, telle que servie (`Choix`).
struct ChoixDeFiltre: Hashable, Sendable {
    let valeur: String
    let libelle: String
}

/// La réponse de la recherche : les lignes, et les valeurs que ses filtres proposent.
struct FichesTrouvees: Hashable, Sendable {
    var lignes: [FicheTrouvee] = []
    var batiments: [ChoixDeFiltre] = []
    var etages: [ChoixDeFiltre] = []
    var natures: [ChoixDeFiltre] = []

    /// La recherche à la frappe, à la règle du site : tous les mots, dans le titre, le sous-titre ou les liens.
    func lignes(contenant texte: String) -> [FicheTrouvee] {
        lignes.filter { Recherche.contientTousLesMots([$0.titre, $0.sousTitre] + $0.liens, texte) }
    }
}

/// Une ligne de la recherche (`LigneRecherche`). `cible` se lit dans ce qui est servi, jamais dans ce qu'on
/// cherchait : la référence d'une personne sans compte (`fiche_sans_compte`, #765) d'abord — sa ligne porte
/// aussi `type: "lot"` et le numéro de son lot —, sinon le `type`.
struct FicheTrouvee: Hashable, Sendable {
    let cible: FicheAOuvrir?
    let titre: String
    var sousTitre: String?
    var liens: [String] = []
    var sansCompte = false
    var aVerifier = 0
}

extension FichesTrouvees {
    init(_ lu: Components.Schemas.ResultatRecherche) {
        let choix = { (servis: [Components.Schemas.Choix]?) in
            (servis ?? []).map { ChoixDeFiltre(valeur: $0.valeur, libelle: $0.libelle) }
        }
        self.init(
            lignes: (lu.lignes ?? []).map(FicheTrouvee.init), batiments: choix(lu.filtres?.batiments),
            etages: choix(lu.filtres?.etages), natures: choix(lu.filtres?.natures))
    }
}

extension FicheTrouvee {
    init(_ lu: Components.Schemas.LigneRecherche) {
        let sansCompte = lu.sansCompte ?? false
        self.init(
            cible: lu.ficheSansCompte?.nulSiVide.map(FicheAOuvrir.sansCompte)
                ?? FicheAOuvrir(type: lu._type, id: lu.id),
            titre: lu.titre,
            // Sans compte, le sous-titre servi le dit, et la pastille aussi : le site ne garde qu'elle.
            sousTitre: sansCompte ? nil : lu.sousTitre?.nulSiVide,
            liens: lu.liens ?? [], sansCompte: sansCompte, aVerifier: lu.nbAVerifier ?? 0)
    }
}
