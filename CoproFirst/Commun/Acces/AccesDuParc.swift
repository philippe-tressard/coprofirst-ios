// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Un badge ou une télécommande de la copropriété (`AccesAdminOut`).
struct AccesDuParc: Hashable, Sendable, Identifiable {
    let type: TypeAcces
    let numero: Int
    var code: String
    var porteurNom: String
    /// Le rang du porteur affiché, nom PUIS prénom, comparable entre Vigik et
    /// télécommandes (#55) : le tri « par porteur » le lit, jamais `porteurNom` (qui
    /// commence par le prénom). Le serveur le calcule parmi toutes les personnes connues,
    /// comptes et fichier des lots (contrat 3.10.0, coprofirst#3607) ; sans personne à
    /// nommer, il suit le dernier.
    var porteurRang: Int
    var porteurId: Int?
    /// La clé du porteur AFFICHÉ, opaque (`porteur_cle`, #937, coprofirst#4424) : deux lignes
    /// à la même clé sont au même porteur, deux clés sont deux personnes, même homonymes. Elle ne s'affiche ni ne
    /// s'interprète ; vide hors du parc (les fiches, le squelette), où rien ne se groupe.
    var porteurCle = ""
    /// Nommé par le fichier des lots, faute de compte (`porteur_sans_compte`, contrat
    /// 3.10.0, #659, au plancher depuis v3.155.0) : une pastille, comme le site.
    var porteurSansCompte = false
    var lotLibelle: String?
    var statut: String
    var chezLocataire: Bool
    /// Ce locataire, nommé par le serveur (`locataire_nom`, contrat 3.41.0, #758).
    var locataireNom: String?
    /// Ce qu'il ouvre, nommé par le serveur (`perimetre_libelle`, contrat 1.24.0, #130).
    var perimetreLibelle: String?
    /// Le prestataire du carnet qui le détient (`prestataire_id`, contrat 3.14.0, coprofirst-ios#690) :
    /// `porteurNom` le nomme, une pastille le dit, comme le site.
    var prestataireId: Int?
    /// Une exception décidée par le conseil (`exception_cs`, contrat 3.14.0, #3702) : ce qu'il
    /// ouvre s'écarte exprès de la règle de la copropriété.
    var exceptionCS = false
    /// Le commentaire du conseil (`commentaire`, contrat 3.14.0, #3702) — servi au conseil
    /// seul, jamais au porteur (`AccesDetenu` ne le porte pas).
    var commentaire: String?

    /// La personne extérieure qui l'a en main (`personne_exterieure`, contrat 3.18.0, au-dessus
    /// du plancher, #720) : sans porteur, le badge reste au lot ; une mention la nomme.
    var personneExterieure: PersonneExterieure?

    /// La dernière modification (`modifie_le`, contrat 3.16.0, #719) : `nil` quand le serveur ne la sait pas.
    var modifieLe: Date?
    /// Qui l'a faite (`modifie_par_nom`) : `nil` avant le 18/12/2026, ou quand le serveur ne la sait pas.
    var modifiePar: String?

    /// Ce que « Corriger l'accès » reprend (#943), lu dans le parc seul ; une fiche ne le remplit pas.
    var lotId: Int?
    var bailId: Int?
    var perimetreCible: [String] = []
    var noteOccupant: String?

    var parUnPrestataire: Bool { prestataireId != nil }

    /// Ce que l'accès ouvre, à montrer : le lieu servi (`""` → rien).
    var lieu: String? { LieuServi.lieu(perimetreLibelle) }

    /// « Chez le locataire — Prénom NOM », sans le nom quand le serveur ne le sert pas ; rien ailleurs.
    var chezQui: String? {
        guard chezLocataire else { return nil }
        return [TextesAcces.chezLeLocataire, locataireNom].compactMap { $0 }.joined(separator: Separateur.tiret)
    }

    var id: String { "\(type.rawValue)-\(numero)" }

    /// Ni lot, ni détenteur, ni prestataire : personne à nommer (`sansPorteur` du site), « En stock ».
    var sansPersonne: Bool { lotLibelle == nil && porteurId == nil && !porteurSansCompte && !parUnPrestataire }

    /// L'ordre « par porteur » du site : le rang servi (#659). Le serveur range le stock en
    /// dernier ; trier à part les lignes sans `porteurId` rejetait en fin les badges du lot sans
    /// détenteur. À rang égal, et là seulement, le stock passe après un porteur non renseigné (#929).
    static func parPorteur(_ a: AccesDuParc, _ b: AccesDuParc) -> Bool {
        guard a.porteurRang == b.porteurRang else { return a.porteurRang < b.porteurRang }
        return !a.sansPersonne && b.sansPersonne
    }
}
