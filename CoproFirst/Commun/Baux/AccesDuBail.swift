// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les badges et télécommandes d'un bail (#754, coprofirst#3934) : ceux du lot, que le conseil confie et
/// reprend tant qu'aucun copropriétaire n'y est inscrit, et l'historique que lisent le conseil et le
/// bailleur. Routes au-dessus du plancher, derrière `VersionContrat.accesDuBail` (contrat 3.36.0) ; le
/// serveur reste le juge.
protocol ServiceAccesDuBail: Sendable {
    /// GET /bailleur/arrivants/{bail_id}/acces : les badges du lot, et ce qui les rend transférables.
    func accesDuLot(bail: Int, dans installation: Installation) async throws -> [AccesDuBail]
    /// POST /bailleur/arrivants/{bail_id}/remettre-acces : les confier au locataire.
    func remettre(_ badges: BadgesDesignes, bail: Int, dans installation: Installation) async throws
    /// POST /bailleur/arrivants/{bail_id}/rendre-acces : les reprendre ; `nil`, TOUS ceux du bail. Rend ceux
    /// qui sont REVENUS : l'avis suit la réponse (coprofirst#3962).
    func rendre(_ badges: BadgesDesignes?, bail: Int, dans installation: Installation) async throws -> [AccesDuBail]
    /// GET /bailleur/acces-des-baux, ou …-du-conseil : ceux de tous les baux en cours, par bail, en UNE lecture
    /// (porte `VersionContrat.badgesDesBaux`, contrat 3.41.0, #756).
    func badgesDesBaux(vusPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [Int: [AccesDuBail]]
    /// GET …/{bail_id}/acces/historique, par la route du conseil ou celle du bailleur.
    func historique(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [RemiseAcces]
}

/// Qui lit les badges d'un bail : l'ÉCRAN le dit, jamais le rôle de qui regarde.
enum LecteurDuBail: Sendable { case conseil, bailleur }

/// Un badge ou une télécommande, candidat pour un bail (`AccesOut`).
struct AccesDuBail: Hashable, Sendable, Identifiable {
    let numero: Int
    /// `vigik` ou `telecommande` : leurs numéros se chevauchent, l'identité tient des deux.
    let type: String
    let code: String
    var statut: String
    var lotId: Int?
    var lot: String?
    var typeDuLot: String?
    var chezLocataire: Bool
    var bailId: Int?
    /// Peut-il partir avec CE bail (`eligible_transfert`), et le faut-il (`recommande`) ? Servis.
    var transferable: Bool
    var recommande: Bool
    /// Pourquoi il ne le peut pas (`motif_non_eligible`), servi.
    var motif: String?

    var id: String { "\(type)-\(numero)" }
    var vigik: Bool { type == TypeAcces.vigik.rawValue }
}

/// Le bail dont on juge les badges : son lot, et ce que la résidence en reprend (`acces-bail.ts` du site, #756).
struct BailDesBadges: Hashable, Sendable {
    let id: Int
    let lotId: Int
    /// Un badge « chez le locataire » du lot sans qu'un bail l'ait remis (l'import, une déclaration) se reprend
    /// aussi, seul ou par « Tout récupérer » : depuis le contrat 3.41.0 (coprofirst#3955, #3962).
    let sansBailCompris: Bool

    init(_ bail: Bail, dans installation: Installation) {
        id = bail.id
        lotId = bail.lotId
        sansBailCompris = installation.sert(.badgesDesBaux)
    }

    /// En main du locataire par CE bail, ou par son lot : il se rend (`seRend`).
    func rend(chezLocataire: Bool, bail: Int?, lot: Int?) -> Bool {
        guard chezLocataire else { return false }
        guard let bail else { return sansBailCompris && lot == lotId }
        return bail == id
    }

    func rend(_ acces: AccesDuBail) -> Bool {
        rend(chezLocataire: acces.chezLocataire, bail: acces.bailId, lot: acces.lotId)
    }

    /// Il peut partir avec ce bail, qui ne l'a pas déjà confié (`seRemet`).
    func remet(_ acces: AccesDuBail) -> Bool {
        acces.transferable && !(acces.chezLocataire && acces.bailId == id)
    }
}

/// Une remise ou un retour d'un badge du bail (`RemiseAccesOut`).
struct RemiseAcces: Hashable, Sendable {
    let type: String
    let code: String
    let geste: String
    /// Vide pour un retour sans auteur : la fin du bail.
    var auteur: String?
    let le: Date
}

/// Les badges qu'un geste désigne (`TransfertAccesIn`).
struct BadgesDesignes: Hashable, Sendable {
    let vigiks: [Int]
    let telecommandes: [Int]

    init(_ acces: [AccesDuBail]) {
        vigiks = acces.filter(\.vigik).map(\.numero).sorted()
        telecommandes = acces.filter { !$0.vigik }.map(\.numero).sorted()
    }

    /// ⚠️ Un corps vide reprend TOUS les badges du bail : un choix vide ne part jamais.
    var vide: Bool { vigiks.isEmpty && telecommandes.isEmpty }
}

/// Les badges d'un bail et ceux qu'on y retient (`ModaleAccesBail.svelte`) : les recommandés le sont
/// d'office ; ceux qu'on retient se transfèrent, ou se récupèrent s'ils sont chez le locataire.
struct ChoixDesAcces: Hashable, Sendable {
    let bail: BailDesBadges
    /// Un copropriétaire est inscrit sur le lot : le conseil lit, il décide seul (`acces_par_le_conseil`).
    let lectureSeule: Bool
    let liste: [AccesDuBail]
    private(set) var retenus: Set<AccesDuBail.ID> = []

    /// `preselection` : à l'ouverture seulement. Relu après un geste, rien n'est retenu, comme sur le
    /// site : un badge tout juste repris ne se propose pas aussitôt au transfert.
    init(bail: BailDesBadges, lectureSeule: Bool, liste: [AccesDuBail], preselection: Bool = true) {
        self.bail = bail
        self.lectureSeule = lectureSeule
        self.liste = liste
        if preselection { retenirLesRecommandes() }
    }

    func retenable(_ acces: AccesDuBail) -> Bool {
        !lectureSeule && acces.transferable && (!acces.chezLocataire || bail.rend(acces))
    }

    mutating func retenirLesRecommandes() {
        retenus = Set(liste.filter { retenable($0) && $0.recommande }.map(\.id))
    }

    mutating func toutLacher() { retenus = [] }

    mutating func basculer(_ acces: AccesDuBail) {
        guard retenable(acces) else { return }
        retenus.formSymmetricDifference([acces.id])
    }

    var aTransferer: [AccesDuBail] { liste.filter { retenus.contains($0.id) && !$0.chezLocataire } }
    var aRecuperer: [AccesDuBail] { liste.filter { retenus.contains($0.id) && $0.chezLocataire } }
    /// « Tout récupérer » : un badge au moins se rend — l'ensemble que le serveur reprend —, et le conseil en
    /// décide.
    var toutRecuperable: Bool { !lectureSeule && liste.contains(where: bail.rend) }
    var recommandes: Bool { liste.contains { retenable($0) && $0.recommande } }
}

/// Les mots des badges d'un bail : ceux du site (`ModaleAccesBail`, `BadgesDuBail`, `HistoriqueAccesBail`).
enum TextesAccesDuBail {
    static var acces: String { Langue.texte("🔑 Accès") }
    static func titre(_ nom: String) -> String { Langue.texte("Accès") + Separateur.tiret + nom }
    static var leCoproprietaireDecide: String {
        Langue.texte("Un copropriétaire est inscrit sur ce lot : il décide seul de ses badges.")
    }
    static var aucun: String { Langue.texte("Aucun Vigik ni télécommande rattaché à ce lot.") }
    static var preselection: String { Langue.texte("Présélection recommandée") }
    static var effacer: String { Langue.texte("Effacer") }
    static var chezLocataire: String { Langue.texte("Chez locataire") }
    static var chezBailleur: String { Langue.texte("Chez bailleur") }
    static var recommande: String { Langue.texte("Recommandé") }
    static var deplier: String { Langue.texte("Déplie l’historique") }
    static var replier: String { Langue.texte("Replie l’historique") }
    static func transferer(_ n: Int) -> String { Langue.texte("Transférer (\(String(n)))") }
    static func recuperer(_ n: Int) -> String { Langue.texte("Récupérer (\(String(n)))") }
    static var toutRecupererQuestion: String {
        Langue.texte("Récupérer tous les accès confiés au locataire pour ce bail ?")
    }
    static var transferes: String { Langue.texte("Accès transférés au locataire") }
    static var badges: String { Langue.texte("Vigik et télécommandes") }
    static var illisibles: String { Langue.texte("Impossible de lire les badges de ce lot.") }
    static var remettre: String { Langue.texte("Remettre au locataire") }
    static var rendre: String { Langue.texte("Rendre au bailleur") }
    static func remettre(_ code: String) -> String { Langue.texte("Remettre \(code) au locataire") }
    static func rendre(_ code: String) -> String { Langue.texte("Rendre \(code) au bailleur") }
    static func remis(_ code: String) -> String { Langue.texte("\(code) remis au locataire") }
    static func rendu(_ code: String) -> String { Langue.texte("\(code) rendu au bailleur") }
    static var historique: String { Langue.texte("📁 Historique des badges") }
    static var historiqueVide: String { Langue.texte("Aucun badge remis ni repris pour ce bail.") }

    /// Qui a remis ou repris le badge ; un retour sans auteur est celui de la fin du bail.
    static func geste(_ remise: RemiseAcces) -> String {
        if remise.geste == "remis" { return Langue.texte("remis au locataire par \(remise.auteur ?? "—")") }
        guard let auteur = remise.auteur else { return Langue.texte("rendu à la fin du bail") }
        return Langue.texte("repris par \(auteur)")
    }
}
