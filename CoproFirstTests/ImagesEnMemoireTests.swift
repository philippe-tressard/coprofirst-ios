// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing
import UIKit

@testable import CoproFirst

// Les photos de `/uploads/` gardées en mémoire (#607) : servies `Cache-Control: private,
// no-store`, elles étaient relues à chaque apparition.

/// Un lecteur qui compte ses lectures, et qu'un test peut faire attendre.
private actor LecteurDePhotos {
    private(set) var lues: [PhotoDemande] = []
    private var attente: CheckedContinuation<Void, Never>?
    private var retenir = false

    func lire(_ demande: PhotoDemande) async -> Data {
        lues.append(demande)
        if retenir { await withCheckedContinuation { attente = $0 } }
        return ServiceSimule.logoDessine(sombre: false)
    }

    func retenirLaProchaine() { retenir = true }
    func relacher() {
        retenir = false
        attente?.resume()
        attente = nil
    }
}

private func photo(_ hote: String, _ chemin: String = "/uploads/annuaire/7.jpg") -> PhotoDemande {
    PhotoDemande(hote: hote, chemin: chemin)
}

@MainActor
@Test func deuxApparitionsDUnePhotoNeLaLisentQuUneFois() async throws {
    let photos = ImagesEnMemoire<PhotoDemande>()
    let lecteur = LecteurDePhotos()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let demande = photo("residence.test")
    let premiere = await photos.charger(demande, lire: lire)
    let seconde = await photos.charger(demande, lire: lire)
    #expect(premiere != nil && premiere === seconde)
    #expect(photos.image(demande) === premiere, "la vue la montre sans attendre, à son retour")
    #expect(await lecteur.lues == [demande])
}

@MainActor
@Test func oublierUnHoteNeVideQueSesPhotos() async throws {
    let photos = ImagesEnMemoire<PhotoDemande>()
    let lecteur = LecteurDePhotos()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let (a, b) = (photo("a.test"), photo("b.test"))
    await photos.charger(a, lire: lire)
    await photos.charger(b, lire: lire)
    photos.oublier { $0.hote == "a.test" }
    #expect(photos.image(a) == nil)
    #expect(photos.image(b) != nil)
    // Revenue, la photo oubliée se relit.
    await photos.charger(a, lire: lire)
    #expect(await lecteur.lues == [a, b, a])
}

@MainActor
@Test func uneLectureEnRouteAuMomentDeLOubliNeSeRangePas() async throws {
    let photos = ImagesEnMemoire<PhotoDemande>()
    let lecteur = LecteurDePhotos()
    await lecteur.retenirLaProchaine()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let demande = photo("partie.test")
    let enRoute = Task { await photos.charger(demande, lire: lire) }
    while await lecteur.lues.isEmpty { await Task.yield() }
    photos.oublier { _ in true }
    await lecteur.relacher()
    _ = await enRoute.value
    #expect(photos.image(demande) == nil, "la session est partie : sa photo ne revient pas")
}

/// Revue de #607 : oublier un hôte n'abandonne pas la lecture en route d'un AUTRE hôte — sa
/// photo se garde, et sa prochaine apparition ne relit rien.
@MainActor
@Test func oublierUnHoteGardeLaLectureEnRouteDUnAutre() async throws {
    let photos = ImagesEnMemoire<PhotoDemande>()
    let lecteur = LecteurDePhotos()
    await lecteur.retenirLaProchaine()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let autre = photo("restee.test")
    let enRoute = Task { await photos.charger(autre, lire: lire) }
    while await lecteur.lues.isEmpty { await Task.yield() }
    photos.oublier { $0.hote == "partie.test" }
    await lecteur.relacher()
    _ = await enRoute.value
    #expect(photos.image(autre) != nil, "la photo de l'autre hôte est gardée")
}

/// La mémoire a un plafond (revue de #607) : une session qui fait défiler des centaines de
/// photos ne les garde pas toutes — la plus ancienne part la première, la dernière lue reste.
@MainActor
@Test func auDelaDuPlafondLaPlusAnciennePart() async throws {
    let lecteur = LecteurDePhotos()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let cout = try #require(UIImage(data: ServiceSimule.logoDessine(sombre: false))).octetsDecodes
    let photos = ImagesEnMemoire<PhotoDemande>(plafondOctets: cout * 2)
    let (a, b, c) = (photo("p.test", "/a.jpg"), photo("p.test", "/b.jpg"), photo("p.test", "/c.jpg"))
    await photos.charger(a, lire: lire)
    await photos.charger(b, lire: lire)
    await photos.charger(c, lire: lire)
    #expect(photos.image(a) == nil, "la plus ancienne est partie")
    #expect(photos.image(b) != nil && photos.image(c) != nil)
    // Relue, une photo redevient la plus récente : c'est b qui part ensuite.
    await photos.charger(a, lire: lire)
    #expect(photos.image(b) == nil && photos.image(c) != nil && photos.image(a) != nil)
}

@MainActor
@Test func laPorteDeLEffacementOublieLesPhotosDeLHote() async throws {
    let lecteur = LecteurDePhotos()
    let lire: @Sendable (PhotoDemande) async throws -> Data = { await lecteur.lire($0) }
    let (partie, restee) = (photo("deconnectee-607.test"), photo("restee-607.test"))
    await ImagesGardees.photos.charger(partie, lire: lire)
    await ImagesGardees.photos.charger(restee, lire: lire)
    ImagesGardees.oublierLesPhotos(de: partie.hote)
    // L'oubli part sur le fil principal : la tâche suivante passe après lui.
    await Task { @MainActor in }.value
    #expect(ImagesGardees.photos.image(partie) == nil)
    #expect(ImagesGardees.photos.image(restee) != nil)
    ImagesGardees.photos.oublier { $0 == restee }
}
