// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import SwiftUI
import Testing
import UIKit

@testable import CoproFirst

// Une photo de `/uploads/` se garde à la taille AFFICHÉE (#619) : entière, celle d'un appareil
// pesait jusqu'à 48 Mo décodée pour un avatar de 72 points, et deux suffisaient à remplir la
// mémoire commune (96 Mo) — l'annuaire relisait le réseau en défilant.

/// Une photo d'appareil, 4032 × 3024 pixels, en JPEG.
private func photoDAppareil(largeur: Int = 4032, hauteur: Int = 3024) -> Data {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let cadre = CGSize(width: largeur, height: hauteur)
    let image = UIGraphicsImageRenderer(size: cadre, format: format).image { contexte in
        UIColor.systemTeal.setFill()
        contexte.fill(CGRect(x: 0, y: 0, width: largeur, height: hauteur))
    }
    return image.jpegData(compressionQuality: 0.5) ?? Data()
}

private func pixels(_ image: UIImage?) -> CGSize {
    guard let image else { return .zero }
    return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
}

@Suite("Vignette — une photo décodée à la taille affichée (#619)")
struct VignetteTests {
    @Test("le côté demandé se prend par paliers : quelques entrées par photo, jamais une par point")
    func paliers() {
        #expect(Vignette.cote(pour: CGSize(width: 72, height: 72), echelle: 3) == 256)
        #expect(Vignette.cote(pour: CGSize(width: 48, height: 40), echelle: 3) == 256)
        #expect(Vignette.cote(pour: CGSize(width: 86, height: 86), echelle: 3) == 384)
        #expect(Vignette.cote(pour: .zero, echelle: 3) == nil)  // pas encore posée : rien ne se lit
    }

    @Test("un avatar gardé ne dépasse pas la taille demandée")
    func avatar() {
        let vue = pixels(Vignette.decoder(photoDAppareil(), cote: 256, remplir: false))
        #expect(max(vue.width, vue.height) <= 256)
        #expect(max(vue.width, vue.height) >= 255)
    }

    @Test("une photo qui REMPLIT son cadre couvre le côté demandé par son petit côté")
    func remplir() {
        let vue = pixels(Vignette.decoder(photoDAppareil(), cote: 256, remplir: true))
        #expect(min(vue.width, vue.height) >= 256)  // sinon recadrée puis agrandie : floue
        #expect(max(vue.width, vue.height) <= 342)  // 256 × 4/3, pas l'image entière
    }

    @Test("une petite photo n'est jamais agrandie")
    func petite() {
        let vue = pixels(Vignette.decoder(photoDAppareil(largeur: 120, hauteur: 90), cote: 256, remplir: true))
        #expect(vue == CGSize(width: 120, height: 90))
    }

    @Test("sans côté, l'image entière ; des octets illisibles, rien")
    func entiere() {
        #expect(pixels(Vignette.decoder(photoDAppareil(largeur: 640, hauteur: 480), cote: nil, remplir: true))
            == CGSize(width: 640, height: 480))
        #expect(Vignette.decoder(Data("pas une image".utf8), cote: 256, remplir: true) == nil)
    }

    @MainActor
    @Test("la mémoire garde la vignette, pas l'image entière, sous la clé de sa taille")
    func memoire() async {
        let memoire = ImagesEnMemoire<PhotoDemande>()
        let demande = PhotoDemande(hote: "a.test", chemin: "/uploads/p.jpg", cote: 256, remplir: false)
        let donnees = photoDAppareil()
        let image = await memoire.charger(demande, lire: { _ in donnees }, decoder: Vignette.decoder(pour: demande))
        #expect(max(pixels(image).width, pixels(image).height) <= 256)
        #expect((image?.octetsDecodes ?? .max) <= 256 * 256 * 4)
        let autre = PhotoDemande(hote: "a.test", chemin: "/uploads/p.jpg", cote: 384, remplir: false)
        #expect(memoire.image(autre) == nil)  // une autre taille, une autre entrée
    }
}

/// Une photo montée dans un cadre CARRÉ (les tuiles de la mosaïque, l'avatar), à la mesure de
/// la vue réelle : l'image qui remplit déborde le cadre, et mesurée avec elle, elle relançait la
/// lecture à une taille gonflée, puis encore (revue de #619).
@MainActor
@Suite("PhotoProtegee — la taille du cadre, pas celle de l'image (#619)")
struct CadreDeLaPhotoTests {
    @Test("une photo 4:3 qui remplit un cadre de 100 points se lit une fois, à 100 points")
    func uneSeuleLecture() async throws {
        let reglages = try #require(UserDefaults(suiteName: "tests.\(UUID().uuidString)"))
        let parcours = Parcours(
            service: ServiceSimule(delai: .milliseconds(1)),
            connues: InstallationsConnues(reglages: reglages, coffre: CoffreEnMemoire()))
        let residence = ServiceSimule.residence
        let chemin = "/uploads/tests/\(UUID().uuidString).jpg"  // 640 × 480 : `PhotoDessinee`
        let cadre = CGSize(width: 100, height: 100)
        let vue = PhotoProtegee(chemin: chemin, installation: residence)
            .frame(width: cadre.width, height: cadre.height)
            .environment(parcours)
            .environment(\.displayScale, 3)
        let fenetre = UIWindow(frame: CGRect(origin: .zero, size: CGSize(width: 300, height: 300)))
        fenetre.windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        fenetre.rootViewController = UIHostingController(rootView: vue)
        fenetre.isHidden = false
        defer { fenetre.isHidden = true }

        func gardee(_ cote: Int?) -> Bool {
            ImagesGardees.photos.image(PhotoDemande(hote: residence.hote, chemin: chemin, cote: cote)) != nil
        }
        let juste = Vignette.cote(pour: cadre, echelle: 3)
        // Mesurée avec l'image (133 × 100 points), la demande passait au palier d'au-dessus.
        let gonflee = Vignette.cote(pour: CGSize(width: 134, height: 100), echelle: 3)
        #expect(juste != gonflee)
        for _ in 0..<250 where !gardee(juste) {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(gardee(juste))
        // La lecture simulée dure 250 ms : une seconde lecture partie au premier affichage serait
        // rangée bien avant cette borne. Un état qui ne doit PAS venir s'attend à une borne.
        for _ in 0..<75 where !gardee(gonflee) {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(!gardee(gonflee))
    }
}
