// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// La TV du compte par le client GÉNÉRÉ (#443) : les routes de LECTURE du compte que la portée
/// « tv » ouvre (coprofirst#3182, `PORTEES["tv"]` du serveur) — `GET /notifications`, `/flux`,
/// `/sondages`, `/idees`, `/annonces` —, et leurs photos (`/uploads/…`, `FichierParJeton`). Rien
/// d'autre : ni `/auth/me`, ni `/sondages/gestes`, ni `/avis`, que la portée refuse (401), et
/// qui feraient oublier l'appairage ; aucune écriture.
///
/// Chaque réponse se lit par la lecture de l'iPhone (`ElementDuFil(item:)`, `Idee(_:)`…), puis
/// se compose par `CompositionDuCompte`, la fonction que l'API simulée emprunte aussi.
extension ServiceEcranAPI: ServiceFilDuHall {
    /// La plus grande photo qu'un élément porte : une photo téléversée sur le site.
    private static let plafondPhoto = 20 * 1024 * 1024

    func fil(_ adresse: URL, jeton: JetonMasque) async throws -> FilDuHall {
        let client = client(adresse, jeton: jeton)
        async let alertes = Self.alertes(client)
        async let fil = Self.fil(client)
        async let sondages = Self.communaute { try await Self.sondages(client) }
        async let idees = Self.communaute { try await Self.idees(client) }
        async let annonces = Self.communaute { try await Self.annonces(client) }
        let (elements, registres) = try await fil
        let lu = try await LectureDuCompte(
            alertes: alertes, fil: elements, registres: registres, sondages: sondages, idees: idees,
            annonces: annonces)
        return CompositionDuCompte.fil(lu)
    }

    func photo(_ chemin: String, _ adresse: URL, jeton: JetonMasque) async throws -> Data {
        let (statut, donnees) = try await appeler {
            try await FichierParJeton.lire(
                chemin, installation: adresse, jeton: jeton, transport: transportOuSession, plafond: Self.plafondPhoto)
        }
        guard statut == 200 else { throw ErreurService.depuisLecture(statut) }
        return donnees
    }

    /// Une lecture de la Communauté : un compte que la Communauté refuse (`exiger_acces` du
    /// serveur, 403 avec son motif) voit la zone vide, ses alertes et son Fil restent. Seul un
    /// jeton refusé (401) fait échouer la lecture entière.
    private static func communaute<T>(_ lire: () async throws -> [T]) async throws -> [T] {
        do { return try await lire() } catch ErreurService.introuvable { return [] }
    }

    private static func alertes(_ client: Client) async throws -> [NotificationRecue] {
        switch try await appeler({ try await client.getNotifications() }) {
        case .ok(let ok): return try ok.body.json.map(NotificationRecue.init(lue:))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    /// Le Fil du compte, et le registre que sert une installation à partir du contrat 2.17.0
    /// (`FluxItem.registre`, au-dessus du plancher : `CorpsServi.garder`).
    private static func fil(_ client: Client) async throws -> ([ElementDuFil], [RegistreDuFil?]) {
        let (sortie, corps) = try await appeler {
            try await CorpsServi.garder { try await client.getFlux(query: .init()) }
        }
        switch sortie {
        case .ok(let ok):
            let items = try ok.body.json.items ?? []
            let servis = Relecture.auDessusDuPlancher(RegistresServis.self, corps: corps)?.items ?? []
            let registres = items.indices.map { rang in
                servis.indices.contains(rang) ? servis[rang].registre.flatMap(RegistreDuFil.init(rawValue:)) : nil
            }
            return (items.map(ElementDuFil.init(item:)), registres)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private static func sondages(_ client: Client) async throws -> [SondageResume] {
        switch try await appeler({ try await client.getSondages() }) {
        case .ok(let ok): return try ok.body.json.map(SondageResume.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private static func idees(_ client: Client) async throws -> [Idee] {
        switch try await appeler({ try await client.getIdees() }) {
        case .ok(let ok): return try ok.body.json.map(Idee.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private static func annonces(_ client: Client) async throws -> [Annonce] {
        switch try await appeler({ try await client.getAnnonces() }) {
        case .ok(let ok): return try ok.body.json.map(Annonce.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}

/// Ce que `GET /flux` sert au-dessus du plancher (contrat 2.17.0) : le registre de chaque
/// élément, dans l'ordre des `items`. Rien que des champs facultatifs.
private struct RegistresServis: Decodable {
    struct Ligne: Decodable { let registre: String? }
    let items: [Ligne]?
}
