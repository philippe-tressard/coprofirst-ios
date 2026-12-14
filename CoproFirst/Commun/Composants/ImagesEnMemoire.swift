// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Des images déjà lues, gardées en mémoire le temps du lancement, à la clé de leur DEMANDE :
/// les logos de résidence (#70) et les photos de `/uploads/` (#607), servies
/// `Cache-Control: private, no-store` — sans quoi chaque apparition relisait le réseau.
///
/// Une même demande faite deux fois pendant sa lecture ne part qu'une fois ; un échec ne se
/// garde pas, la prochaine apparition réessaie. `oublier(si:)` efface ce qui doit partir avec
/// une session (la porte `oublierCeQuiEstGarde`) : une lecture encore en route quand on
/// oublie ne se range pas.
@MainActor
@Observable
final class ImagesEnMemoire<Cle: Hashable & Sendable> {
    private var images: [Cle: UIImage] = [:]
    @ObservationIgnored private var enCours: [Cle: Task<UIImage?, Never>] = [:]
    /// Change à chaque oubli : une lecture partie avant ne range pas son image.
    @ObservationIgnored private var generation = 0

    init() {}

    /// L'image déjà lue pour cette demande, sans rien lire.
    func image(_ demande: Cle) -> UIImage? {
        images[demande]
    }

    /// L'image de cette demande : de la mémoire, sinon lue par `lire` — `nil` si elle
    /// n'a pas pu l'être (réseau, réponse illisible).
    @discardableResult
    func charger(_ demande: Cle, lire: @escaping @Sendable (Cle) async throws -> Data) async -> UIImage? {
        if let image = images[demande] { return image }
        if let tache = enCours[demande] { return await tache.value }
        let partie = generation
        let tache = Task { () -> UIImage? in
            guard let donnees = try? await lire(demande) else { return nil }
            return UIImage(data: donnees)
        }
        enCours[demande] = tache
        let image = await tache.value
        guard partie == generation else { return image }
        enCours[demande] = nil
        if let image { images[demande] = image }
        return image
    }

    /// Efface les images dont la demande répond à `condition`, et ce qui est en route.
    func oublier(si condition: (Cle) -> Bool) {
        images = images.filter { !condition($0.key) }
        enCours.removeAll()
        generation += 1
    }
}

/// Les mémoires d'images de l'app, une par sorte de demande.
@MainActor
enum ImagesGardees {
    /// Les logos : la pastille, la feuille et la connexion les partagent.
    static let logos = ImagesEnMemoire<LogoDemande>()
    /// Les photos de `/uploads/`, par hôte et chemin ; oubliées avec la session de l'hôte.
    static let photos = ImagesEnMemoire<PhotoDemande>()

    /// Les photos d'un hôte partent avec sa session : appelé par la porte de l'effacement
    /// (`ServiceAPI.oublierCeQuiEstGarde`) et sa réplique simulée, de n'importe quel fil.
    nonisolated static func oublierLesPhotos(de hote: String) {
        Task { @MainActor in photos.oublier { $0.hote == hote } }
    }
}

/// Une photo protégée : son installation (l'hôte) et son chemin sous `/uploads/`.
struct PhotoDemande: Hashable, Sendable {
    let hote: String
    let chemin: String
}
