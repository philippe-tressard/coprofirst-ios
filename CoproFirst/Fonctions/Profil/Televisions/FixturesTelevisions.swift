// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// Les TV que l'API simulée sert — le JSON de `GET /televisions` et de `POST /televisions`,
/// lu par le type GÉNÉRÉ puis par le MÊME branchement que le service réel, et jugé contre le
/// contrat par `scripts/verifier-fixtures.py`. La seconde n'a encore rien lu.
enum FixturesTelevisions {
    typealias Reponse = FixturesAcces.Reponse

    /// GET /televisions → `[TelevisionLue]`, la plus récente d'abord comme le serveur les sert.
    static let televisions = #"""
        [
          {"id": 7, "nom": "Chambre", "cree_le": "2026-11-28T20:10:00Z", "vu_le": null,
           "expire_le": "2026-12-28T20:10:00Z"},
          {"id": 3, "nom": "Salon", "cree_le": "2026-11-02T10:15:00Z", "vu_le": "2026-11-29T08:42:00Z",
           "expire_le": "2026-12-29T08:42:00Z"}
        ]
        """#

    /// POST /televisions → `TelevisionConfirmee` : la forme de la réponse, pour le juge.
    static let appairage = #"""
        {"nom": "Salon"}
        """#

    static let parSchema: [Reponse] = [
        Reponse(nom: "televisions", schema: "TelevisionLue", json: televisions),
        Reponse(nom: "appairage", schema: "TelevisionConfirmee", json: appairage),
    ]

    static func televisionsLues() throws -> [TelevisionDuCompte] {
        try Relecture.generee([Components.Schemas.TelevisionLue].self, json: televisions).map(TelevisionDuCompte.init)
    }

    /// Le seul code que l'API simulée reconnaît — celui qu'affiche l'Apple TV simulée
    /// (`ServeurEcranSimule`) : tout autre rend la phrase du serveur (`routers/televisions`).
    static let codeAffiche = "BCDF-GHJK"
    static let codeInconnu = "Code inconnu ou expiré — affichez un nouveau code sur la TV."
    /// Le plafond du serveur (`TELEVISIONS_PAR_COMPTE`), et sa phrase (409).
    static let parCompte = 8
    static let tropDeTelevisions = "8 TV au plus — retirez-en une avant d'en appairer une autre."
}

/// Les TV de l'installation simulée, à la forme du serveur (`routers/televisions`, v3.131.0) :
/// tout compte connecté appaire, quel que soit son profil ; sans session, 401 comme
/// `get_current_user` ; une TV inconnue rend 404 « TV introuvable ».
extension ServiceSimule: ServiceTelevisions {
    func televisions(dans installation: Installation) async throws -> [TelevisionDuCompte] {
        try await Task.sleep(for: .milliseconds(250))
        try exigerSession(installation)
        return try modifierSimule(depuis: FixturesTelevisions.televisionsLues) { $0 }
    }

    func appairerTelevision(_ saisie: SaisieTelevision, dans installation: Installation) async throws -> String {
        try await Task.sleep(for: .milliseconds(350))
        try exigerSession(installation)
        try modifierSimule(depuis: FixturesTelevisions.televisionsLues) { liste in
            guard liste.count < FixturesTelevisions.parCompte else {
                throw ErreurService.refus(.init(phrase: FixturesTelevisions.tropDeTelevisions))
            }
            guard saisie.lettres == SaisieTelevision(code: FixturesTelevisions.codeAffiche).lettres else {
                throw ErreurService.refus(.init(phrase: FixturesTelevisions.codeInconnu))
            }
            // Ce que le serveur ferait quand la TV vient chercher son jeton : elle naît.
            let neuve = TelevisionDuCompte(
                id: (liste.map(\.id).max() ?? 0) + 1, nom: saisie.nomSaisi, creeLe: .now, vuLe: nil,
                expireLe: .now.addingTimeInterval(30 * 86_400))
            liste.insert(neuve, at: 0)
        }
        return saisie.nomSaisi
    }

    func retirerTelevision(_ id: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try exigerSession(installation)
        try modifierSimule(depuis: FixturesTelevisions.televisionsLues) { liste in
            guard liste.contains(where: { $0.id == id }) else {
                throw ErreurService.refus(.init(phrase: "TV introuvable"))
            }
            liste.removeAll { $0.id == id }
        }
    }
}
#endif
