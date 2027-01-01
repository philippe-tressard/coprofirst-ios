// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce qu'un accès sert hors du type généré (`LUS_UN_A_UN`, #727), relu dans le corps servi (`CorpsServi.garder`)
/// d'`AccesPorteur` (Mes lots & accès) et d'`AccesAdminOut` (le parc du conseil) — UNE lecture
/// par liste, par numéro d'accès. Une liste à la fois : les numéros des badges et des
/// télécommandes se chevauchent.
/// - `personne_exterieure` et `peut_confier` (contrat 3.18.0, coprofirst#3777, #720), et dans la
///   personne `masquee` (contrat 4.29.0, coprofirst#4181) ;
/// - `note_occupant` et `modifie_le` d'`AccesPorteur` (contrat 3.27.0, coprofirst#3849) : la
///   note que le conseil écrit POUR l'occupant, et la date de la dernière modification, sans
///   son auteur ;
/// - `locataire_nom` d'`AccesAdminOut` (contrat 3.41.0, coprofirst#3957, #758) : chez qui est le badge remis ;
/// - `porteur_cle` d'`AccesAdminOut` (contrat 4.55.0, coprofirst#4424, #937) : ce qui réunit les accès d'un porteur.
///
/// 🔴 `commentaire` ne se lit pas ici, et ne s'y ajoute jamais : le commentaire du conseil est à
/// lui seul (coprofirst#3701) — un texte libre parle de personnes. L'occupant lit la note, l'AUTRE
/// texte, écrit pour être lu.
struct AccesServisAuDessus: Sendable {
    private let parId: [Int: Champs]

    /// Le corps d'une liste servie ; `nil`, illisible ou d'une installation antérieure :
    /// ni personne, ni geste, ni note, ni date (défaut fermé).
    init(corps: Data?) {
        let relus = Relecture.auDessusDuPlancher([Champs].self, corps: corps) ?? []
        parId = Dictionary(
            relus.compactMap { lu in lu.id.map { ($0, lu) } }, uniquingKeysWith: { premier, _ in premier })
    }

    /// La personne qui a en main l'accès `id` : une fiche sans fonction ou sans nom n'en est pas une.
    func personne(_ id: Int) -> PersonneExterieure? {
        guard let lue = parId[id]?.personneExterieure, let numero = lue.id,
            let fonction = lue.fonction, !fonction.isEmpty, let nom = lue.nom, !nom.isEmpty
        else { return nil }
        return PersonneExterieure(id: numero, fonction: fonction, nom: nom, telephone: lue.telephone,
                                  courriel: lue.courriel, masquee: lue.masquee ?? false)
    }

    func locataireNom(_ id: Int) -> String? { parId[id]?.locataireNom?.nulSiVide }

    /// La clé du porteur affiché, opaque ; absente ou vide : aucune, le nom réunit (#937).
    func porteurCle(_ id: Int) -> String? { parId[id]?.porteurCle?.nulSiVide }

    /// Le prédicat du geste, SERVI (`auth/appartenance.peut_confier_badge`) — absent : non.
    func peutConfier(_ id: Int) -> Bool { parId[id]?.peutConfier ?? false }

    /// La note du conseil pour l'occupant, blancs retirés ; vide ou absente : aucune (`note_occupant`
    /// de `MesAcces.svelte`, lue `?.trim()`).
    func noteOccupant(_ id: Int) -> String? {
        let note = parId[id]?.noteOccupant?.trimmingCharacters(in: .whitespacesAndNewlines)
        return note?.isEmpty == false ? note : nil
    }

    /// La dernière modification, lue à la règle des dates de l'app (`FormatsDuSite.lire`). Relue en
    /// TEXTE : une date illisible n'éteint qu'elle-même, jamais la personne ni le geste de la liste.
    func modifieLe(_ id: Int) -> Date? { FormatsDuSite.lire(parId[id]?.modifieLe) }

    /// Les champs d'un accès, tous facultatifs (`Relecture`, clés en `snake_case`).
    private struct Champs: Decodable, Sendable {
        let id: Int?
        let personneExterieure: PersonneLue?
        let peutConfier: Bool?
        let noteOccupant: String?
        let modifieLe: String?
        let locataireNom: String?
        let porteurCle: String?
    }

    private struct PersonneLue: Decodable, Sendable {
        let id: Int?
        let fonction: String?
        let nom: String?
        let telephone: String?
        let courriel: String?
        let masquee: Bool?
    }
}
