// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import Observation

/// La diffusion du Fil du compte en tuiles (#429, #443) : la dernière lecture, la carte du carrousel en tête
/// — et le rythme (`CadenceDuHall`) qui les fait avancer. Une tuile s'ouvre d'un clic (#582) : plus
/// rien ne grandit seul.
///
/// Le réseau manque : la dernière lecture reste à l'écran. Le jeton est retiré ou échu (401) :
/// `retire` passe à vrai, et l'écran revient à l'appairage.
@MainActor @Observable
final class DiffusionDuFil {
    private(set) var fil: FilDuHall = .vide
    /// Une première lecture a répondu : avant, l'écran attend ; après, un Fil vide se dit.
    private(set) var lue = false
    private(set) var retire = false
    /// La carte du carrousel en tête, par son rang dans le reste du Fil.
    private(set) var premiere = 0
    /// La télécommande tient le carrousel (le focus y est, ou une tuile est ouverte) : il
    /// n'avance plus seul, il suit le glissé (#582).
    var carrouselRetenu = false

    let residence: Installation
    private let jeton: JetonMasque
    private let service: any ServiceFilDuHall
    private let attendre: @Sendable (Duration) async throws -> Void
    /// La grille immobile (Debug : `-sans-cadence`, pour la mesurer) : aucun cran.
    private let sansCadence: Bool
    private var cadence = CadenceDuHall()
    private var photos: [SourcePhoto: [String: Data]] = [:]

    init(
        residence: Installation, jeton: JetonMasque, service: any ServiceFilDuHall, sansCadence: Bool = false,
        attendre: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.residence = residence
        self.jeton = jeton
        self.service = service
        self.sansCadence = sansCadence
        self.attendre = attendre
    }

    var grille: GrilleDuHall { GrilleDuHall(fil) }

    /// Les cartes du carrousel à l'écran.
    var carrousel: [ElementDuHall] { grille.carrousel(depuis: premiere, places: MiseTV.placesCarrousel) }

    /// Lit, puis suit la cadence jusqu'à l'arrêt de la tâche ou au retrait de l'écran.
    func diffuser() async {
        await relire()
        while !retire {
            var (geste, attente) = cadence.prochain()
            // Une grille immobile ne bouge pas : seule la lecture continue.
            while sansCadence, geste != .relire { (geste, attente) = cadence.prochain() }
            do { try await attendre(attente) } catch { return }
            switch geste {
            case .relire: await relire()
            case .cran: if !carrouselRetenu { avancer() }
            }
        }
    }

    /// Le Fil relu remplace l'ancien ; la carte en tête du carrousel garde sa place si elle y est
    /// encore.
    func relire() async {
        do {
            let lu = try await service.fil(residence.adresse, jeton: jeton)
            let enTete = carrousel.first?.id
            fil = lu
            premiere = grille.reste.firstIndex { $0.id == enTete } ?? 0
            photos = photos.filter { source, _ in sert(source) }
            lue = true
        } catch ErreurService.sessionExpiree {
            retire = true
        } catch {
            // Hors ligne ou serveur muet : la dernière lecture reste, la prochaine dira.
        }
    }

    /// Un cran du carrousel : `+1`, la première carte sort à gauche et une carte entre à droite ;
    /// `-1`, l'inverse (le glissé vers la gauche au bord du carrousel). En boucle ; un carrousel
    /// qui tient entier ne bouge pas.
    func avancer(_ pas: Int = 1) {
        let nombre = grille.reste.count
        guard grille.defile(places: MiseTV.placesCarrousel) else { return }
        premiere = ((premiere + pas) % nombre + nombre) % nombre
    }

    /// La photo de ce rang, lue une fois avec le jeton (#928 : une à une, chacune s'affiche dès
    /// qu'elle arrive). `nil`, elle ne se lit pas — refusée comprise : `/uploads` passe par Caddy, et
    /// les lectures de l'API disent seules un jeton retiré ; elle se relira à la prochaine ouverture.
    func photo(_ rang: Int, de source: SourcePhoto) async -> Data? {
        let chemins = chemins(source)
        guard chemins.indices.contains(rang) else { return nil }
        let chemin = chemins[rang]
        if let connue = photos[source]?[chemin] { return connue }
        guard let lue = try? await service.photo(chemin, residence.adresse, jeton: jeton) else { return nil }
        photos[source, default: [:]][chemin] = lue
        return lue
    }

    /// L'adresse que porte le QR code d'un élément : son chemin servi, sur le site de la résidence
    /// — un lien universel, que l'app ouvre ; le site sinon, après connexion.
    func adresse(_ lien: String) -> URL? { URL(string: lien, relativeTo: residence.adresse)?.absoluteURL }

    private func sert(_ source: SourcePhoto) -> Bool {
        switch source {
        case .element(let id): fil.elements.contains { $0.id == id }
        case .annonce(let id): fil.communaute.annonces.contains { $0.id == id }
        }
    }

    /// Les chemins servis des photos d'une source, dans la dernière lecture.
    private func chemins(_ source: SourcePhoto) -> [String] {
        switch source {
        case .element(let id): fil.elements.first { $0.id == id }?.photos ?? []
        case .annonce(let id): fil.communaute.annonces.first { $0.id == id }?.photos ?? []
        }
    }
}
