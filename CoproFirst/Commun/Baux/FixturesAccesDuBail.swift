// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les badges d'un bail que l'API simulée sert (#754, #770, contrat 3.36.0) : du JSON à la forme
/// des routes, lu par les types générés puis par le MÊME branchement que le service réel, confronté au
/// schéma par `scripts/verifier-fixtures.py`. Tout est inventé.
enum FixturesAccesDuBail {
    typealias Reponse = ReponseSimulee

    /// GET /bailleur/arrivants/5/acces → `[AccesOut]` : la place 450, sans copropriétaire inscrit.
    /// Un parking ne reçoit pas de Vigik : le serveur n'en liste aucun. La télécommande 43 est chez le locataire
    /// sans qu'un bail l'ait remise (l'import) : elle se rend depuis le contrat 3.41.0 (coprofirst#3955, #756).
    static let place450 = #"""
        [
          {"id": 41, "code": "TC-4501", "type": "telecommande", "lot_id": 450, "lot_label": "Place 5 & 6 (lot 450)",
           "lot_type": "parking", "lot_libelle_type": "Parking", "statut": "actif", "chez_locataire": false,
           "bail_id": null, "cree_le": "2025-03-01T10:00:00Z", "eligible_transfert": true, "recommande": true,
           "motif_non_eligible": null},
          {"id": 43, "code": "TC-4503", "type": "telecommande", "lot_id": 450, "lot_label": "Place 5 & 6 (lot 450)",
           "lot_type": "parking", "lot_libelle_type": "Parking", "statut": "actif", "chez_locataire": true,
           "bail_id": null, "cree_le": "2024-09-01T10:00:00Z", "eligible_transfert": true, "recommande": false,
           "motif_non_eligible": null},
          {"id": 42, "code": "TC-4502", "type": "telecommande", "lot_id": 450, "lot_label": "Place 5 & 6 (lot 450)",
           "lot_type": "parking", "lot_libelle_type": "Parking", "statut": "perdu", "chez_locataire": false,
           "bail_id": null, "cree_le": "2024-03-01T10:00:00Z", "eligible_transfert": false, "recommande": false,
           "motif_non_eligible": "Accès inactif"}
        ]
        """#

    /// GET /bailleur/arrivants/6/acces → `[AccesOut]` : le logement 15, dont le copropriétaire est inscrit.
    static let logement15 = #"""
        [
          {"id": 41, "code": "B4501A15", "type": "vigik", "lot_id": 15, "lot_label": "Logement 21 (lot 15)",
           "lot_type": "appartement", "lot_libelle_type": "Appartement – T3", "statut": "actif",
           "chez_locataire": true, "bail_id": 6, "cree_le": "2025-01-10T09:00:00Z", "eligible_transfert": true,
           "recommande": false, "motif_non_eligible": null}
        ]
        """#

    /// GET …/6/acces/historique → `[RemiseAccesOut]`, du plus récent au plus ancien : une remise, et le
    /// retour sans auteur de la fin du bail d'avant.
    static let historique = #"""
        [
          {"type": "vigik", "code": "B4501A15", "geste": "remis", "auteur": "Camille EXEMPLE",
           "le": "2026-12-01T10:15:00Z"},
          {"type": "vigik", "code": "B4501A15", "geste": "rendu", "auteur": null, "le": "2026-11-30T18:00:00Z"}
        ]
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "accesPlace450", schema: "AccesOut", json: place450),
        Reponse(nom: "accesLogement15", schema: "AccesOut", json: logement15),
        Reponse(nom: "historiqueDuBail", schema: "RemiseAccesOut", json: historique),
    ]

    static func lus(bail: Int) throws -> [AccesDuBail] {
        let json = [5: place450, 6: logement15][bail] ?? "[]"
        return try Relecture.generee([Components.Schemas.AccesOut].self, json: json).map(AccesDuBail.init)
    }

    static func historiqueLu(bail: Int) throws -> [RemiseAcces] {
        guard bail == 6 else { return [] }
        return try Relecture.generee([Components.Schemas.RemiseAccesOut].self, json: historique).map(RemiseAcces.init)
    }
}

/// Les badges simulés d'un bail et ce que les gestes en font, comme le serveur : seuls les candidats du
/// lot partent, une liste vide les reprend TOUS, chaque geste s'écrit à l'historique.
final class BadgesSimules: @unchecked Sendable {
    static let partage = BadgesSimules()
    private let verrou = NSLock()
    private var badges: [Int: [AccesDuBail]] = [:]
    private var remises: [Int: [RemiseAcces]] = [:]

    func acces(bail: Int) throws -> [AccesDuBail] {
        try verrou.withLock { try badges[bail] ?? FixturesAccesDuBail.lus(bail: bail) }
    }

    func historique(bail: Int) throws -> [RemiseAcces] {
        try verrou.withLock { try remises[bail] ?? FixturesAccesDuBail.historiqueLu(bail: bail) }
    }

    func remettre(_ designes: BadgesDesignes, bail: Int) throws -> [AccesDuBail] {
        try changer(bail: bail, geste: "remis") { acces in
            guard designes.contient(acces.type, acces.numero) else { return false }
            acces.chezLocataire = true
            acces.bailId = bail
            acces.recommande = false
            return true
        }
    }

    /// `sansBailCompris` : un badge du lot chez le locataire sans bail revient aussi (contrat 3.41.0).
    func rendre(_ designes: BadgesDesignes, bail: Int, sansBailCompris: Bool = false) throws -> [AccesDuBail] {
        try changer(bail: bail, geste: "rendu") { acces in
            guard acces.bailId == bail || (sansBailCompris && acces.bailId == nil && acces.chezLocataire),
                designes.vide || designes.contient(acces.type, acces.numero) else { return false }
            acces.chezLocataire = false
            acces.bailId = nil
            acces.recommande = acces.transferable
            return true
        }
    }

    /// Les badges du bailleur vivent parmi ses accès (`AccesSimules`) ; leur histoire, ici, avec celle du conseil.
    func noter(_ acces: [AccesDetenu], geste: String, bail: Int) throws {
        try verrou.withLock {
            let avant = try remises[bail] ?? FixturesAccesDuBail.historiqueLu(bail: bail)
            remises[bail] = acces.map { Self.ligne($0.type, $0.code, geste) } + avant
        }
    }

    private static func ligne(_ type: String, _ code: String, _ geste: String) -> RemiseAcces {
        RemiseAcces(type: type, code: code, geste: geste, auteur: "Camille EXEMPLE", le: .now)
    }

    private func changer(bail: Int, geste: String, _ changement: (inout AccesDuBail) -> Bool) throws
        -> [AccesDuBail] {
        try verrou.withLock {
            var changes: [AccesDuBail] = []
            var liste = try badges[bail] ?? FixturesAccesDuBail.lus(bail: bail)
            var lignes = try remises[bail] ?? FixturesAccesDuBail.historiqueLu(bail: bail)
            for rang in liste.indices where changement(&liste[rang]) {
                changes.append(liste[rang])
                lignes.insert(Self.ligne(liste[rang].type, liste[rang].code, geste), at: 0)
            }
            badges[bail] = liste
            remises[bail] = lignes
            return changes
        }
    }
}

extension BadgesDesignes {
    func contient(_ type: String, _ numero: Int) -> Bool {
        (type == TypeAcces.vigik.rawValue ? vigiks : telecommandes).contains(numero)
    }
}

extension ServiceSimule: ServiceAccesDuBail {
    func acces(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [AccesDuBail] {
        try await repondre(installation)
        guard lecteur == .bailleur else { return try BadgesSimules.partage.acces(bail: bail) }
        return try AccesSimules.partage.candidats(pour: bailDuBailleur(bail))
    }

    func remettre(_ badges: BadgesDesignes, bail: Int, par lecteur: LecteurDuBail, dans installation: Installation)
        async throws -> [AccesDuBail] {
        try await repondre(installation)
        guard lecteur == .bailleur else { return try BadgesSimules.partage.remettre(badges, bail: bail) }
        let sien = try bailDuBailleur(bail)
        let partis = try AccesSimules.partage.remettre(badges, a: sien)
        try BadgesSimules.partage.noter(partis, geste: "remis", bail: bail)
        return partis.map { AccesDuBail($0, pour: sien) }
    }

    func rendre(_ badges: BadgesDesignes?, bail: Int, par lecteur: LecteurDuBail, dans installation: Installation)
        async throws -> [AccesDuBail] {
        try await repondre(installation)
        if lecteur == .bailleur {
            let sien = try bailDuBailleur(bail)
            let revenus = try AccesSimules.partage.recuperer(badges, bail: bail)
            try BadgesSimules.partage.noter(revenus, geste: "rendu", bail: bail)
            return revenus.map { AccesDuBail($0, pour: sien) }
        }
        return try BadgesSimules.partage.rendre(
            badges ?? BadgesDesignes([]), bail: bail, sansBailCompris: installation.sert(.badgesDesBaux))
    }

    /// Les MÊMES badges que la feuille des accès (le conseil) ou que « Mes badges » (le bailleur).
    func badgesDesBaux(vusPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [Int: [AccesDuBail]] {
        try await Task.sleep(for: .milliseconds(200))
        guard installation.sert(.badgesDesBaux) else { throw ErreurService.depuisLecture(404) }
        let baux = try lecteur == .conseil ? BauxSimules.partage.conseil() : BauxSimules.partage.plancher()
        return try Dictionary(
            uniqueKeysWithValues: baux.enCours.map { bail in
                let siens =
                    try lecteur == .conseil
                    ? BadgesSimules.partage.acces(bail: bail.id) : AccesSimules.partage.sousLeBail(bail)
                return (bail.id, siens)
            })
    }

    func historique(bail: Int, vuPar lecteur: LecteurDuBail, dans installation: Installation) async throws
        -> [RemiseAcces] {
        try await repondre(installation)
        return try BadgesSimules.partage.historique(bail: bail)
    }

    private func bailDuBailleur(_ bail: Int) throws -> Bail {
        guard let sien = try BauxSimules.partage.plancher().first(where: { $0.id == bail }) else {
            throw ErreurService.depuisLecture(404)
        }
        return sien
    }

    private func repondre(_ installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        guard installation.sert(.accesDuBail) else { throw ErreurService.depuisLecture(404) }
    }
}
#endif
