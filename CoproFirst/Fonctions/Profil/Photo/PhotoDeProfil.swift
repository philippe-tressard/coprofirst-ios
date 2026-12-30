// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La photo de profil (#893, jumeau coprofirst-android#798) : ses mots, sa préparation, son envoi.
enum TextesPhoto {
    static var titre: String { Langue.texte("Photo de profil") }
    static var changer: String { Langue.texte("Changer la photo") }
    static var ajouter: String { Langue.texte("Ajouter une photo") }
    static var retirer: String { Langue.texte("Retirer la photo") }
    static var retiree: String { Langue.texte("Photo de profil retirée") }
    static var autre: String { Langue.texte("Choisir une autre photo") }
    static var quiLaVoit: String {
        Langue.texte("Toute personne qui a un compte dans la résidence peut voir cette photo.")
    }
    static var envoi: String { Langue.texte("Envoi…") }
    static var reussie: String { Langue.texte("Photo de profil mise à jour") }
    static var illisible: String { Langue.texte("Impossible de lire l'image.") }
    static var sansPhoto: String { Langue.texte("Utilisateur sans photo") }
}

enum PhotoAEnvoyer {
    static let coteMax = 800

    /// Un JPEG redressé, de `coteMax` pixels au plus, réécrit depuis les seuls pixels : ni lieu, ni date,
    /// ni appareil ne partent. `nil` : des octets qui ne sont pas une image.
    static func preparer(_ donnees: Data) -> Data? {
        Vignette.decoder(donnees, cote: coteMax, remplir: false)?.jpegData(compressionQuality: 0.85)
    }
}

/// La photo choisie se lit puis se prépare (iCloud peut tarder) : un seul choix à la fois, le dernier.
@MainActor
@Observable
final class LectureDePhoto {
    private(set) var enCours = false
    private var tache: Task<Void, Never>?

    @discardableResult
    func lire(
        _ donnees: @escaping @Sendable () async -> Data?, choisie: @escaping (Data) -> Void,
        illisible: @escaping () -> Void
    ) -> Task<Void, Never> {
        tache?.cancel()
        enCours = true
        let tache = Task {
            let jpeg = await Self.preparer(donnees)
            guard !Task.isCancelled else { return }
            enCours = false
            if let jpeg { choisie(jpeg) } else { illisible() }
        }
        self.tache = tache
        return tache
    }

    func abandonner() {
        tache?.cancel()
        enCours = false
    }

    /// Hors du fil principal, et annulée avec la tâche qui l'attend.
    private nonisolated static func preparer(_ donnees: @Sendable () async -> Data?) async -> Data? {
        await donnees().flatMap(PhotoAEnvoyer.preparer)
    }
}

/// Une photo choisie, jusqu'à ce que le serveur la garde : ce que la feuille montre.
@MainActor
@Observable
final class EnvoiDePhoto: Identifiable {
    private(set) var jpeg: Data
    private(set) var echec: String?
    private(set) var enCours = false
    /// `echec` vient d'un envoi, qui se refait ; une image illisible ne se « réessaie » pas.
    private(set) var aRefaire = false
    /// Un envoi est parti : au retour, le Profil relit le compte, même après un abandon arrivé trop tard.
    private(set) var parti = false
    private var tache: Task<Void, any Error>?

    init(jpeg: Data) {
        self.jpeg = jpeg
    }

    func choisir(_ autre: Data) {
        (jpeg, echec, aRefaire) = (autre, nil, false)
    }

    func illisible() {
        (echec, aRefaire) = (TextesPhoto.illisible, false)
    }

    /// `true` : le serveur a gardé la photo et personne n'a abandonné. Un échec se lit dans `echec`,
    /// la photo choisie reste.
    func envoyer(_ envoi: @escaping @Sendable (Data) async throws -> Void) async -> Bool {
        guard !enCours else { return false }
        (enCours, echec, parti) = (true, nil, true)
        defer { enCours = false }
        let photo = jpeg
        let tache = Task { try await envoi(photo) }
        self.tache = tache
        do {
            try await tache.value
            return !tache.isCancelled
        } catch {
            if !tache.isCancelled { (echec, aRefaire) = (ErreurService.depuis(error).phrase, true) }
            return false
        }
    }

    func abandonner() {
        tache?.cancel()
    }
}
