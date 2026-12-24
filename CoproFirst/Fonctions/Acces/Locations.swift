// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Un bail vu de son locataire (`LocationOut`, contrat 4.5.0, #767) : le bail, son lot, son propriétaire, et les
/// badges qui lui ont été confiés avec lui.
struct Location: Hashable, Sendable, Identifiable {
    let bail: Bail
    let lot: LotDuCompte
    let proprietaire: PersonneDuBail
    /// Son propriétaire (`bailleur_cle`), opaque : ses lots loués font une carte. Vide : il n'a pas de compte.
    let cleProprietaire: String
    let badges: [AccesDuBail]

    var id: Int { bail.id }
}

/// Ce que l'écran sait des baux du locataire : une lecture qui échoue ne se rend jamais comme « aucun bail ».
enum LocationsLues: Equatable {
    /// La résidence ne les sert pas (sous le contrat 4.5.0) : l'écran garde son bail unique (`mon-bail`).
    case nonServies
    case illisibles(String)
    case lues([Location])
}

extension Location {
    /// Une location servie — le MÊME branchement pour le service réel et l'API simulée.
    init(_ servie: Components.Schemas.LocationOut) {
        self.init(
            bail: Bail(
                id: servie.id, lotId: servie.lotId, statut: servie.statut.brute, dateEntree: servie.dateEntree,
                entreeConnue: servie.dateEntreeConnue ?? true, dateSortiePrevue: servie.dateSortiePrevue,
                dateSortieReelle: servie.dateSortieReelle, objets: (servie.objets ?? []).map(ObjetRemis.init)),
            lot: LotDuCompte(
                id: servie.lotId, numero: servie.lotNumero ?? FormatsDuSite.tiret, type: servie.lotType,
                typeAppartement: servie.lotTypeAppartement, etage: servie.lotEtage, superficie: servie.lotSuperficie,
                batimentNom: servie.lotBatimentNom, libelleTypeComplet: servie.lotLibelleTypeComplet,
                etageLibelle: servie.lotEtageLibelle, nomServi: servie.lotNom?.nulSiVide),
            proprietaire: PersonneDuBail(
                nom: servie.bailleurNomAffiche.nulSiVide ?? TextesAcces.proprietaireSansCompte,
                courriel: servie.bailleurEmail?.nulSiVide, telephone: servie.bailleurTelephone?.nulSiVide,
                role: TextesAcces.votreProprietaire),
            cleProprietaire: servie.bailleurCle ?? "", badges: (servie.acces ?? []).map(AccesDuBail.init))
    }
}

extension ObjetRemis {
    /// Un objet que le locataire a reçu (`ObjetRecuOut`) : le même, sans les notes du bailleur.
    init(_ objet: Components.Schemas.ObjetRecuOut) {
        self.init(
            id: objet.id, type: objet._type.brute, libelle: objet.libelle, quantite: objet.quantite,
            reference: objet.reference, statut: objet.statut.brute, remisLe: objet.remisLe, renduLe: objet.renduLe)
    }
}
