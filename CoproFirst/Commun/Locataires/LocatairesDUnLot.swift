// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Deux locataires sur un même lot (coprofirst#4323, #887) : le serveur dit l'hypothèse et les lots en cause, le
/// conseil la confirme ou enregistre le départ de celui qui est parti. L'app ne rapproche rien elle-même.
struct SecondLocataire: Hashable, Sendable, Identifiable {
    let ancien: LocataireDUnLot
    let nouveau: LocataireDUnLot
    /// `meme_foyer`, `remplacement`, `a_confirmer` — ou une valeur d'une résidence plus récente.
    let hypothese: String
    let lots: [String]
    var proprietaire: String?
    var decideLe: Date?
    var decidePar: String?
    /// Faux : un même foyer reconnu, rien n'est attendu — son départ reste possible.
    var aDecider = true

    var id: String { "\(ancien.ref) \(nouveau.ref)" }

    /// Aucun geste tant que le compte du nouveau attend sa validation.
    var gestesOuverts: Bool { !nouveau.aValider }
    /// Seul un locataire qui tient des lots peut être dit parti.
    var partisPossibles: [LocataireDUnLot] { [ancien, nouveau].filter { !$0.lots.isEmpty } }
    /// Qui la feuille du départ coche à son ouverture : l'ancien s'il peut partir, sinon personne — le nouveau
    /// se désigne, jamais d'office (le départ de la mauvaise personne s'enregistrerait sans choix).
    var partiRetenu: String? { partisPossibles.contains(ancien) ? ancien.ref : nil }
}

struct LocataireDUnLot: Hashable, Sendable, Identifiable {
    /// Ce qui le désigne dans les gestes.
    let ref: String
    let nom: String
    var arriveLe: Date?
    /// `nil` : il n'a pas de compte.
    var inscritLe: Date?
    var aValider = false
    /// Ceux que son départ libère.
    var lots: [String] = []

    var id: String { ref }
}

/// Les locataires qui se sont suivis sur un lot, du locataire en place au plus ancien.
struct LocatairesSuccessifsDUnLot: Hashable, Sendable, Identifiable {
    let id: Int
    let lot: String
    let locataires: [Passage]

    struct Passage: Hashable, Sendable {
        let nom: String
        var depuis: Date?
        var jusquAu: Date?
        var enPlace = false
    }
}

extension LocataireDUnLot {
    init(_ lu: Components.Schemas.LocataireLu) {
        self.init(
            ref: lu.ref, nom: lu.nomAffiche, arriveLe: lu.arriveLe.flatMap(FormatsDuSite.lire),
            inscritLe: lu.inscritLe.flatMap(FormatsDuSite.lire), aValider: lu.aValider ?? false, lots: lu.lots)
    }
}

extension SecondLocataire {
    init(_ lu: Components.Schemas.SecondLocataireLu) {
        self.init(
            ancien: .init(lu.ancien), nouveau: .init(lu.nouveau), hypothese: lu.hypothese.brute, lots: lu.lots,
            proprietaire: lu.proprietaire, decideLe: lu.decideLe, decidePar: lu.decidePar, aDecider: lu.aDecider)
    }
}

extension LocatairesSuccessifsDUnLot {
    init(_ lu: Components.Schemas.LocatairesDuLot) {
        self.init(
            id: lu.lotId, lot: lu.lotNom,
            locataires: lu.locataires.map {
                .init(
                    nom: $0.nomAffiche, depuis: $0.depuis.flatMap(FormatsDuSite.lire),
                    jusquAu: $0.jusquAu.flatMap(FormatsDuSite.lire), enPlace: $0.enPlace)
            })
    }
}

/// Les routes du conseil et de l'administration, derrière `installation.sert(.secondsLocataires)`. Chaque geste
/// rend la liste à jour ; un refus (409) dit que la situation a changé : la liste se relit.
protocol ServiceLocatairesDUnLot: Sendable {
    func secondsLocataires(_ installation: Installation) async throws -> [SecondLocataire]
    func memeFoyer(_ cas: SecondLocataire, dans installation: Installation) async throws -> [SecondLocataire]
    func depart(
        de parti: LocataireDUnLot, le jour: Date, _ cas: SecondLocataire, dans installation: Installation
    ) async throws -> [SecondLocataire]
    func locatairesSuccessifs(_ installation: Installation) async throws -> [LocatairesSuccessifsDUnLot]
}

extension ServiceAPI: ServiceLocatairesDUnLot {
    func secondsLocataires(_ installation: Installation) async throws -> [SecondLocataire] {
        let sortie = try await appeler { try await client(installation.adresse).getAdminSecondsLocataires() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(SecondLocataire.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func memeFoyer(_ cas: SecondLocataire, dans installation: Installation) async throws -> [SecondLocataire] {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminSecondsLocatairesMemeFoyer(
                body: .json(.init(ancien: cas.ancien.ref, nouveau: cas.nouveau.ref)))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(SecondLocataire.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func depart(
        de parti: LocataireDUnLot, le jour: Date, _ cas: SecondLocataire, dans installation: Installation
    ) async throws -> [SecondLocataire] {
        let sortie = try await appeler {
            try await client(installation.adresse).postAdminSecondsLocatairesDepart(
                body: .json(
                    .init(
                        ancien: cas.ancien.ref, dateSortie: FormatsDuSite.jourISO(jour), nouveau: cas.nouveau.ref,
                        parti: parti.ref)))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(SecondLocataire.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func locatairesSuccessifs(_ installation: Installation) async throws -> [LocatairesSuccessifsDUnLot] {
        let sortie = try await appeler { try await client(installation.adresse).getAdminLocatairesSuccessifs() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(LocatairesSuccessifsDUnLot.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}
