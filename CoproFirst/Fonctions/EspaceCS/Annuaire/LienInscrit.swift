// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le lien d'une fiche de l'annuaire à un inscrit (#924, coprofirst#4414) : qui il est, et ce que la personne en a
/// décidé. Ce que le serveur sert (`userId`, `inscrit`, `aRevoir`) ne se recalcule pas ici.
struct LienInscrit: Hashable, Sendable {
    var userId: Int?
    /// « Prénom NOM » de l'inscrit (`inscrit_nom_affiche`).
    var inscrit: String?
    /// La fiche ne dit plus ni le prénom ni le nom de cet inscrit (`lien_a_revoir`).
    var aRevoir = false
    /// « Délier » : part avec la fiche (`lien_retire`), sans quoi le serveur relierait le même nom.
    var retire = false
    /// Un lien à revoir que la personne garde, ou qu'elle a trouvé ainsi : il ne se redemande pas.
    var garde = false

    /// La fiche a changé de personne sans que son lien la suive : la question se pose.
    var aTrancher: Bool { userId != nil && aRevoir && !garde }
}

/// Ce qu'un membre du conseil et un interlocuteur du syndic ont en commun : une identité, et un lien.
protocol FicheAnnuaire: Hashable, Sendable {
    /// La fiche a un logement ; le syndic n'habite pas ici.
    static var logee: Bool { get }
    var id: Int? { get set }
    var genre: String? { get set }
    var prenom: String? { get set }
    var nom: String? { get set }
    var nomServi: String? { get set }
    var lien: LienInscrit { get set }
    var batimentNom: String? { get }
    /// Le logement trouvé d'après le nom remplace l'ancien.
    mutating func loger(_ trouve: Rapprochement)
}

extension FicheAnnuaire {
    var nomAffiche: String { FormatsDuSite.nom(affiche: nomServi, prenom: prenom, nom: nom) }
}

/// Le conseil ou le syndic : ses fiches, que chaque enregistrement envoie toutes.
protocol CompositionAnnuaire: Hashable, Sendable {
    associatedtype Membre: FicheAnnuaire
    var membres: [Membre] { get set }
}

extension CompositionAnnuaire {
    /// Telle qu'on la découvre : un lien déjà à revoir n'est pas né d'une saisie d'ici, il se garde.
    func lue() -> Self {
        var copie = self
        for i in copie.membres.indices { copie.membres[i].lien.garde = copie.membres[i].lien.aRevoir }
        return copie
    }

    /// La réponse à un enregistrement : les liens sont ceux du serveur, les décisions celles qu'on a envoyées. Le
    /// serveur rend les fiches dans l'ordre reçu.
    func retenue(de envoyee: Self) -> Self {
        var copie = self
        for (i, fiche) in envoyee.membres.enumerated() where copie.membres.indices.contains(i) {
            copie.membres[i].lien.retire = fiche.lien.retire
            copie.membres[i].lien.garde = fiche.lien.garde
        }
        return copie
    }

    /// Pose la fiche à sa place, trouvée à son numéro — sinon en dernier —, et rend son rang.
    mutating func poser(_ fiche: Membre) -> Int {
        if let id = fiche.id, let rang = membres.firstIndex(where: { $0.id == id }) {
            membres[rang] = fiche
            return rang
        }
        membres.append(fiche)
        return membres.count - 1
    }

    mutating func garderLeLien(de id: Int?) {
        if let rang = membres.firstIndex(where: { $0.id == id }) { membres[rang].lien.garde = true }
    }
}
