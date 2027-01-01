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
/// oublie ne se range pas. Un plafond d'octets décodés borne la mémoire : au-delà, la plus
/// anciennement lue part la première, la dernière reste toujours.
@MainActor
@Observable
final class ImagesEnMemoire<Cle: Hashable & Sendable> {
    private var images: [Cle: UIImage] = [:]
    @ObservationIgnored private var enCours: [Cle: Task<UIImage?, Never>] = [:]
    /// Change à chaque oubli de la demande : une lecture partie avant ne range pas son image.
    /// Par demande : oublier un hôte n'abandonne pas les lectures d'un autre (revue de #607).
    @ObservationIgnored private var generations: [Cle: Int] = [:]
    /// L'ordre des lectures, de la plus ancienne à la plus récente, et leur poids décodé.
    @ObservationIgnored private var ordre: [Cle] = []
    @ObservationIgnored private var octets = 0
    private let plafondOctets: Int?

    init(plafondOctets: Int? = nil) {
        self.plafondOctets = plafondOctets
    }

    /// L'image déjà lue pour cette demande, sans rien lire.
    func image(_ demande: Cle) -> UIImage? {
        images[demande]
    }

    /// La plus récemment lue des images dont la demande répond à `condition`, sans rien lire :
    /// une autre taille d'une photo, le temps de mesurer son cadre (#619).
    func image(ou condition: (Cle) -> Bool) -> UIImage? {
        ordre.last(where: condition).flatMap { images[$0] }
    }

    /// L'image de cette demande : de la mémoire, sinon lue par `lire` puis décodée par `decoder`,
    /// hors du fil principal (une photo à sa taille affichée, `Vignette`, #619) — `nil` si elle
    /// n'a pas pu l'être (réseau, réponse illisible).
    @discardableResult
    func charger(
        _ demande: Cle, lire: @escaping @Sendable (Cle) async throws -> Data,
        decoder: @escaping @Sendable (Data) -> UIImage? = { UIImage(data: $0) }
    ) async -> UIImage? {
        if let image = images[demande] { return image }
        if let tache = enCours[demande] { return await tache.value }
        let partie = generations[demande, default: 0]
        let tache = Task { () -> UIImage? in
            guard let donnees = try? await lire(demande) else { return nil }
            return await Task.detached(priority: .userInitiated) { decoder(donnees) }.value
        }
        enCours[demande] = tache
        let image = await tache.value
        guard partie == generations[demande, default: 0] else { return image }
        enCours[demande] = nil
        if let image { ranger(image, pour: demande) }
        return image
    }

    private func ranger(_ image: UIImage, pour demande: Cle) {
        images[demande] = image
        ordre.removeAll { $0 == demande }
        ordre.append(demande)
        octets = ordre.reduce(0) { $0 + (images[$1]?.octetsDecodes ?? 0) }
        guard let plafondOctets else { return }
        while octets > plafondOctets, ordre.count > 1 {
            let ancienne = ordre.removeFirst()
            octets -= images.removeValue(forKey: ancienne)?.octetsDecodes ?? 0
        }
    }

    /// Efface les images dont la demande répond à `condition`, et leurs lectures en route.
    func oublier(si condition: (Cle) -> Bool) {
        for demande in enCours.keys where condition(demande) {
            enCours[demande] = nil
            generations[demande, default: 0] += 1
        }
        images = images.filter { !condition($0.key) }
        ordre.removeAll(where: condition)
        octets = ordre.reduce(0) { $0 + (images[$1]?.octetsDecodes ?? 0) }
    }
}

/// Les mémoires d'images de l'app, une par sorte de demande.
@MainActor
enum ImagesGardees {
    /// Les logos : la pastille, la feuille et la connexion les partagent.
    static let logos = ImagesEnMemoire<LogoDemande>()
    /// Les photos de `/uploads/`, par hôte, chemin et taille affichée (`Vignette`, #619) ;
    /// oubliées avec la session de l'hôte, et bornées à 96 Mo décodés.
    static let photos = ImagesEnMemoire<PhotoDemande>(plafondOctets: 96 << 20)

    /// Les photos d'un hôte partent avec sa session : appelé par la porte de l'effacement
    /// (`ServiceAPI.oublierCeQuiEstGarde`) et sa réplique simulée, de n'importe quel fil.
    nonisolated static func oublierLesPhotos(de hote: String) {
        Task { @MainActor in photos.oublier { $0.hote == hote } }
    }
}

/// Une photo protégée : son installation (l'hôte), son chemin sous `/uploads/`, et la taille
/// où elle s'affiche — le côté en pixels (`Vignette.cote`), `nil` pour l'image entière, et si
/// elle remplit son cadre (#619). Deux tailles d'une même photo sont deux entrées ; gardée hors
/// ligne ou non, deux aussi : lue d'abord depuis l'Espace CS, elle ne serait jamais gardée (#952).
struct PhotoDemande: Hashable, Sendable {
    let hote: String
    let chemin: String
    var cote: Int?
    var remplir = true
    var garder = true
}

extension Vignette {
    /// Le décodage d'une demande, pour `ImagesEnMemoire.charger` — ici, et non dans `Vignette`, que
    /// l'Apple TV compile sans la mémoire d'images de l'iPhone (#928).
    static func decoder(pour demande: PhotoDemande) -> @Sendable (Data) -> UIImage? {
        let (cote, remplir) = (demande.cote, demande.remplir)
        return { decoder($0, cote: cote, remplir: remplir) }
    }
}

extension UIImage {
    /// Ce que l'image pèse décodée en mémoire : ses pixels, quatre octets chacun.
    var octetsDecodes: Int {
        Int(size.width * scale) * Int(size.height * scale) * 4
    }
}
