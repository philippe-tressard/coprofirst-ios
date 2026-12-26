// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// L'historique d'un bail — qui a fait quoi, et quand, badges compris — et les baux supprimés
/// (coprofirst#3974, #767). Routes au-dessus du plancher, derrière `VersionContrat.historiqueDuBail`
/// (contrat 4.5.0) : chacun lit par la SIENNE, le serveur tait au locataire ce qui ne le regarde pas.
protocol ServiceHistoriqueDuBail: Sendable {
    /// GET /bailleur/baux/{bail_id}/historique, …/arrivants/… (conseil) ou …/mes-locations/… (locataire).
    func historiqueDuBail(_ bail: Int, vuPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [GesteDuBail]
    /// GET /bailleur/baux-supprimes, …-du-conseil ou /bailleur/mes-locations-supprimees.
    func bauxSupprimes(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws
        -> [BailSupprime]
    /// GET /bailleur/mes-locations : TOUS les baux du locataire, terminés compris — `mon-bail` n'en sert qu'un.
    func mesLocations(_ installation: Installation) async throws -> [Location]
}

/// Qui lit des baux : l'ÉCRAN le dit, jamais le rôle de qui regarde. Le locataire n'a pas de route pour les
/// badges d'un bail (`LecteurDuBail`) : ils arrivent avec ses locations.
enum LecteurDesBaux: CaseIterable, Sendable { case conseil, bailleur, locataire }

/// Un geste fait sur un bail (`GesteBailOut`) : les phrases arrivent composées par le serveur, dans la langue de
/// qui lit, et s'affichent telles quelles.
struct GesteDuBail: Hashable, Sendable {
    let texte: String
    /// Le mot laissé avec le geste, texte brut (contrat 4.18.0, #820).
    var commentaire: String?
    var precisions: [String] = []
    /// `nil` : un geste sans auteur, celui d'une tâche du serveur.
    var auteur: String?
    let le: Date
}

/// Un bail qui n'existe plus, et ce qui s'y était fait (`BailSupprimeOut`).
struct BailSupprime: Hashable, Sendable, Identifiable {
    let id: Int
    let lot: String
    let supprimeLe: Date
    let historique: [GesteDuBail]
}

/// Les historiques qu'un écran de baux sait lire : son lecteur, et la résidence qui les sert.
struct HistoriquesDesBaux: Sendable {
    let lecteur: LecteurDesBaux
    let installation: Installation
    private let service: any ServiceHistoriqueDuBail

    /// `nil` sous la porte : aucune de ces routes ne part.
    init?(_ service: Any?, vusPar lecteur: LecteurDesBaux, dans installation: Installation) {
        guard installation.sert(.historiqueDuBail), let service = service as? any ServiceHistoriqueDuBail
        else { return nil }
        self.lecteur = lecteur
        self.installation = installation
        self.service = service
    }

    func gestes(_ bail: Int) async throws -> [GesteDuBail] {
        try await service.historiqueDuBail(bail, vuPar: lecteur, dans: installation)
    }

    func supprimes() async throws -> [BailSupprime] {
        try await service.bauxSupprimes(vusPar: lecteur, dans: installation)
    }
}

/// L'historique plié sous chaque bail — UN seul : celui du bail contient déjà les remises de badges.
enum HistoriqueSousLeBail {
    case duBail(HistoriquesDesBaux)
    /// Une résidence entre les contrats 3.36.0 et 4.5.0, au bailleur (#754).
    case desBadges(@MainActor (Bail) async throws -> [RemiseAcces])

    var historiques: HistoriquesDesBaux? {
        if case .duBail(let historiques) = self { historiques } else { nil }
    }
}

/// Les mots de l'historique d'un bail : ceux du site (`BlocBail`, `LignesHistoriqueBail`, `BauxSupprimes`).
enum TextesHistoriqueDuBail {
    static var titre: String { Langue.texte("📁 Historique du bail") }
    static var vide: String {
        Langue.texte("""
            Aucun geste enregistré. Ceux d’avant la mise en service de cet historique n’y figurent pas.
            """)
    }
    static var supprimes: String { Langue.texte("📁 Baux supprimés") }
    static var supprimesIllisibles: String { Langue.texte("Impossible de lire les baux supprimés") }
    static func supprimeLe(_ date: String) -> String { Langue.texte("supprimé le \(date)") }

    /// « par Camille EXEMPLE · 2 déc. 2026, 11:15 » ; sans auteur, la date seule.
    static func signature(_ geste: GesteDuBail) -> String {
        let date = FormatsDuSite.dateHeure(geste.le)
        return geste.auteur.map { Langue.texte("par \($0)") + Separateur.point + date } ?? date
    }
}
