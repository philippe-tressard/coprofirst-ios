// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Un lot où ranger un accès : son nom servi et son copropriétaire, tels que la recherche des fiches les sert.
struct LotDuParc: Hashable, Sendable, Identifiable {
    let id: Int
    let titre: String
    let coproprietaire: String?
    /// Le rang de son copropriétaire, nom puis prénom ; `nil` : personne à ranger, il passe après.
    let rang: Int?

    /// « Prénom NOM — Logement 21 (lot 15) » : c'est par son copropriétaire qu'on cherche un lot.
    var libelle: String { [coproprietaire, titre].compactMap { $0 }.joined(separator: Separateur.tiret) }

    /// Les lots servis, sans les lignes qui nomment une personne SANS compte : elles portent le numéro de son lot.
    static func lus(_ servi: Components.Schemas.ResultatRecherche) -> [LotDuParc] {
        (servi.lignes ?? []).filter { $0.sansCompte != true }.map {
            LotDuParc(
                id: $0.id, titre: $0.titre, coproprietaire: $0.coproprietaire?.nulSiVide, rang: $0.rangCoproprietaire)
        }
    }
}

/// Tout ce que la feuille d'un accès propose, lu AVANT qu'elle s'ouvre à la saisie.
///
/// 🔴 Aucune de ces lectures ne se remplace par une liste vide : sans les baux, un badge remis au locataire se
/// lirait « personne de connu » et l'enregistrer le lui reprendrait ; sans les ouvertures permises, la
/// restriction disparaîtrait. Un échec se dit, et se réessaie.
struct PropositionsAcces: Sendable {
    let ouvertures: [TypeAcces: OuverturesPermises]
    let arbre: ArbreDesPerimetres
    var baux: [Bail]
    var lots: [LotDuParc]
    /// La nature de chaque lot (`appartement`, `parking`…) : ceux du type d'accès passent devant.
    let natures: [Int: String]
    var detenteurs: DetenteursPossibles

    /// Les mêmes, plus ce que l'accès a DÉJÀ et que les listes ne citent pas — un compte désactivé, un prestataire
    /// archivé, un bail supprimé — sous son nom servi : la feuille montre qui l'a, au lieu de le dire à personne.
    func avec(_ acces: AccesDuParc) -> PropositionsAcces {
        var lus = self
        if let id = acces.lotId, !lots.contains(where: { $0.id == id }) {
            lus.lots.append(
                LotDuParc(id: id, titre: acces.lotLibelle ?? FormatsDuSite.tiret, coproprietaire: nil, rang: nil))
        }
        if let id = acces.porteurId, !detenteurs.comptes.contains(where: { $0.id == id }) {
            lus.detenteurs.comptes.append(
                .init(id: id, nom: acces.chezLocataire ? acces.locataireNom ?? acces.porteurNom : acces.porteurNom))
        }
        if let id = acces.prestataireId, !detenteurs.prestataires.contains(where: { $0.id == id }) {
            lus.detenteurs.prestataires.append(.init(id: id, nom: acces.porteurNom))
        }
        if let id = acces.bailId, !baux.contains(where: { $0.id == id }) {
            lus.baux.append(
                Bail(
                    id: id, lotId: acces.lotId ?? 0, statut: "actif", locataireId: acces.porteurId, dateEntree: "",
                    entreeConnue: false, objets: [], locataireNomServi: acces.locataireNom))
        }
        return lus
    }

    func suitLeLot(_ type: TypeAcces) -> Bool { ouvertures[type]?.suitLeLot ?? false }

    /// Les portes d'un type, au rang servi — toutes celles de l'arbre quand la résidence ne restreint rien —, puis
    /// celles qu'il ouvre déjà et qui n'y sont plus : elles se voient, et se retirent.
    func portes(_ type: TypeAcces, ouvertes: Set<String>) -> [Porte] {
        let servis = ouvertures[type]?.codes ?? []
        let permis = servis.isEmpty ? Perimetre.aSaisir(arbre.noeuds).map(\.code) : servis
        let restees = ouvertes.subtracting(permis).sorted()
        return (permis + restees).map { Porte(code: $0, libelle: nom($0)) }
    }

    struct Porte: Hashable, Sendable, Identifiable {
        let code: String
        let libelle: String
        var id: String { code }
    }

    /// Le nom d'une porte ; celui d'un lieu sorti de l'arbre ne se connaît plus, et son code ne se montre pas.
    func nom(_ porte: String) -> String { arbre.noeud(porte)?.libelle ?? ReplisServis.valeur }

    /// Les lots, ceux de la nature du type d'abord — un badge va au logement, une télécommande à la place —, puis
    /// au rang de leur copropriétaire.
    func lots(pour type: TypeAcces) -> [LotDuParc] {
        let nature = type == .vigik ? "appartement" : "parking"  // langue : interne
        return lots.sorted { a, b in
            let (deA, deB) = (natures[a.id] == nature, natures[b.id] == nature)
            guard deA == deB else { return deA }
            return (a.rang ?? .max, a.id) < (b.rang ?? .max, b.id)
        }
    }

    func nomDuLot(_ id: Int) -> String? { lots.first { $0.id == id }?.titre }
}

extension ServiceCoproFirst {
    /// Les six lectures ensemble ; une seule qui échoue, et rien ne se saisit.
    func propositionsDAcces(_ installation: Installation) async throws -> PropositionsAcces {
        guard let parc = self as? any ServiceBadgesCS, let arrivants = self as? any ServiceArrivants
        else { throw ErreurService.inattendue(501) }
        async let ouvertures = parc.ouverturesPermises(installation)
        async let noeuds = parc.perimetres(installation)
        async let baux = arrivants.bauxDuConseil(installation)
        async let lots = parc.lotsNommes(installation)
        async let tous = arrivants.tousLesLots(installation)
        async let detenteurs = detenteursPossibles(installation)
        return try await PropositionsAcces(
            ouvertures: ouvertures, arbre: ArbreDesPerimetres(noeuds), baux: baux, lots: lots,
            natures: Dictionary(tous.map { ($0.id, $0.type ?? "") }, uniquingKeysWith: { premier, _ in premier }),
            detenteurs: detenteurs)
    }
}
