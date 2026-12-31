// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import OpenAPIRuntime

/// Ce que l'app relit de `meta.affaire` d'un élément du fil — la ligne de pastilles
/// d'une affaire (`flux/commun.pastilles_affaire`) : ses dates et son délai (`EcheanceDuFil`,
/// #75), ses natures (`NatureDeLaCarte`, #78), qui la lit et son lieu (#129, #130), ses suites (coprofirst#3853) — et les pièces
/// jointes de l'élément. `meta` est un dictionnaire libre du contrat, donc relu (`Relecture`) ;
/// une lecture, plusieurs usages.
struct MetaDuFil: Decodable {
    let affaire: AffaireServie?
    /// Les pièces jointes de l'élément (`meta.photos_urls`, `meta.fichiers_urls`), que la
    /// carte signale (`VignettePieces`) et que le résumé montre (`PiecesJointesView`).
    let photosUrls: [String]?
    let fichiersUrls: [String]?
    /// Le texte d'un dossier, en extrait : du texte brut, sans balise, coupé au mot par le serveur
    /// (`strip_html`, 300 caractères) — sa carte ne porte dans `detail` que le libellé de
    /// l'événement (#928). Illisible, il n'emporte pas le reste. D'autres rubriques servent cette
    /// clé (un contrat, un diagnostic) : `ElementDuFil.poser` ne la garde que pour un dossier.
    let description: Tolere<String>?

    var pieces: PiecesJointes { PiecesJointes(urls: (photosUrls ?? []) + (fichiersUrls ?? [])) }

    struct AffaireServie: Decodable {
        let debut: String?
        let fin: String?
        let echeance: EcheanceServie?
        /// Les natures que le serveur DÉRIVE (`utils/nature_affaire`) — jamais redérivées ici.
        let natures: [String]?
        /// « Qui la lit », servie (contrat 1.22.0) — illisible, elle n'emporte pas le reste.
        let lecture: Tolere<Lecture>?
        /// Le lieu du badge 🔹 (contrat 1.24.0) : `""` pour le périmètre par défaut.
        let perimetreLibelle: String?
        /// L'affaire presse (`TicketRead.urgente`, la pastille « ⚡ Urgent ») : le liseré rouge
        /// de sa carte (#700). Absent : non.
        let urgente: Bool?
        /// Le serveur efface cette carte au Fil (`nature_affaire.discret_au_fil` : un Bug, #733) :
        /// LU, jamais redérivé de la catégorie. Absent (installation plus ancienne) : pleine.
        let discret: Bool?
        /// Le nombre de suites que CE lecteur voit (`nombre_suites`, coprofirst#3853) : la pastille
        /// de la gouttière (`PastilleSuites`). Absent (installation antérieure) : aucune ; illisible,
        /// il n'emporte pas le reste.
        let nombreSuites: Tolere<Int>?
        /// Qui a la main et, chez eux, les prestataires (coprofirst#4056, #819), avec l'état qui
        /// teinte la capsule. Absent (installation antérieure) : aucune ; illisible, il n'emporte
        /// pas le reste.
        let aLaMain: Tolere<String>?
        let prestatairesEnMain: Tolere<String>?
        let statut: Tolere<String>?
        let suiviActualite: Tolere<String>?
        /// Le jour de reprise d'un dossier en stand-by (coprofirst#4298, #879) ; absent ou illisible : aucune pastille.
        let standByReprise: Tolere<String>?
    }

    struct EcheanceServie: Decodable {
        let etat: String
        let libelle: String?
        let plusieursJours: Bool?
    }

    /// `nil` si `meta` est absent ou illisible.
    init?(meta: OpenAPIObjectContainer?) {
        guard let meta else { return nil }
        // `Relecture` relit une liste d'objets libres : un seul, ici.
        guard let lu = (try? Relecture.lire([MetaDuFil].self, depuis: [meta]))?.first else { return nil }
        self = lu
    }

    /// Le même `meta`, en JSON — l'API simulée le sert ainsi, à la forme du serveur.
    init?(json: String) {
        guard let lu = try? Relecture.lire(MetaDuFil.self, json: Data(json.utf8)) else { return nil }
        self = lu
    }
}
