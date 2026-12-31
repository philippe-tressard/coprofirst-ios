// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreImage
import Foundation
import Testing

@testable import CoproFirst

/// La diffusion du Fil (#429) : la relecture, le réseau qui manque, le retrait, le carrousel qui
/// avance seul ou à la télécommande (#582), les photos, le QR code — sur le serveur simulé de l'écran.

@MainActor
private func diffusion(
    _ serveur: ServeurFilSimule, attendre: @escaping @Sendable (Duration) async throws -> Void = { _ in }
) -> DiffusionDuFil {
    DiffusionDuFil(residence: residenceDuHall(), jeton: "jeton-1", service: serveur, attendre: attendre)
}

private func reste(_ numeros: [Int]) -> FilDuHall {
    FilDuHall(elements: numeros.map { elementDuHall($0, .fil) })
}

/// Relu, le Fil garde la carte en tête du carrousel si elle y est encore ; sinon, la première.
@MainActor
@Test func laRelectureGardeLaCarteALEcran() async {
    let serveur = ServeurFilSimule(lecture: .success(reste([1, 2, 3, 4, 5, 6])))
    let modele = diffusion(serveur)
    await modele.relire()
    #expect(await serveur.jetonsPresentes == ["jeton-1"], "la lecture présente le jeton de l'écran")
    modele.avancer()
    modele.avancer()
    #expect(modele.carrousel.first?.titre == "Élément 3")
    await serveur.regler(lecture: .success(reste([9, 3, 4, 5, 6, 7])))
    await modele.relire()
    #expect(modele.carrousel.first?.titre == "Élément 3" && modele.premiere == 1)
    await serveur.regler(lecture: .success(reste([8, 9, 10, 11, 12])))
    await modele.relire()
    #expect(modele.carrousel.first?.titre == "Élément 8")
}

/// Hors ligne : la dernière lecture reste à l'écran. Jeton retiré (401) : l'écran le sait.
@MainActor
@Test func sansReseauLaDerniereLectureReste() async throws {
    let fil = try FilSimule.fil()
    let serveur = ServeurFilSimule(lecture: .success(fil))
    let modele = diffusion(serveur)
    await modele.relire()
    await serveur.regler(lecture: .failure(.horsLigne))
    await modele.relire()
    #expect(modele.fil == fil && modele.lue && !modele.retire)
    await serveur.regler(lecture: .failure(.sessionExpiree))
    await modele.relire()
    #expect(modele.retire)
}

/// Le carrousel ne bouge pas quand le Fil a moins de cartes que de places.
@MainActor
@Test func unCarrouselCourtNeDefilePas() async {
    let modele = diffusion(ServeurFilSimule(lecture: .success(reste([1, 2]))))
    await modele.relire()
    modele.avancer()
    modele.avancer(-1)
    #expect(modele.premiere == 0 && modele.carrousel.map(\.titre) == ["Élément 1", "Élément 2"])
}

/// Au glissé (#582), le carrousel avance dans les deux sens, en boucle : vers la gauche depuis la
/// première carte, la dernière du Fil revient en tête.
@MainActor
@Test func leCarrouselAvanceDansLesDeuxSensEnBoucle() async {
    let modele = diffusion(ServeurFilSimule(lecture: .success(reste([1, 2, 3, 4, 5, 6]))))
    await modele.relire()
    modele.avancer(-1)
    #expect(modele.carrousel.map(\.titre) == ["Élément 6", "Élément 1", "Élément 2", "Élément 3"])
    modele.avancer(1)
    modele.avancer(1)
    #expect(modele.carrousel.first?.titre == "Élément 2")
}

/// La boucle suit la cadence : le carrousel avance d'un cran toutes les 13 s, le Fil se relit —
/// et plus rien ne grandit seul (#582). Tant que la télécommande le retient, il ne bouge pas.
@MainActor
@Test func leCarrouselAvanceSeulSaufQuandIlEstRetenu() async throws {
    for retenu in [false, true] {
        let serveur = ServeurFilSimule(lecture: .success(reste([1, 2, 3, 4, 5, 6])))
        let horloge = HorlogeSimulee()
        let modele = DiffusionDuFil(
            residence: residenceDuHall(), jeton: "j", service: serveur,
            attendre: { duree in
                horloge.attendre(duree)
                if horloge.attentes.count == 4 { await serveur.regler(lecture: .failure(.sessionExpiree)) }
            })
        modele.carrouselRetenu = retenu
        await modele.diffuser()
        #expect(modele.retire)
        #expect((modele.premiere == 0) == retenu, retenu ? "retenu, il ne bouge pas" : "il avance seul")
        #expect(await serveur.lectures >= 2, "le Fil se relit toutes les \(RythmeTV.relectureDuFil)")
    }
}

/// La grille immobile (`-sans-cadence`, pour la mesurer au simulateur) : aucun cran, et le Fil se
/// relit quand même.
@MainActor
@Test func sansCadenceLaGrilleNeBougePasEtLeFilSeRelit() async throws {
    let serveur = ServeurFilSimule(lecture: .success(try FilSimule.fil()))
    let horloge = HorlogeSimulee()
    let modele = DiffusionDuFil(
        residence: residenceDuHall(), jeton: "j", service: serveur, sansCadence: true,
        attendre: { duree in
            horloge.attendre(duree)
            if horloge.attentes.count == 5 { await serveur.regler(lecture: .failure(.sessionExpiree)) }
        })
    await modele.diffuser()
    #expect(modele.retire)
    #expect(modele.premiere == 0, "aucun cran du carrousel")
    #expect(await serveur.lectures >= 3, "le Fil se relit")
}

/// Chaque photo se lit une fois avec le jeton ; celles d'un élément qui n'est plus servi
/// s'oublient à la relecture.
@MainActor
@Test func lesPhotosSeLisentUneFoisPuisSOublient() async {
    let serveur = ServeurFilSimule(lecture: .success(FilDuHall(elements: [elementDuHall(1, .fil, photos: 2)])))
    let modele = diffusion(serveur)
    await modele.relire()
    let source = SourcePhoto.element("ticket_ouvert:1")
    for rang in [0, 1, 0, 1] { #expect(await modele.photo(rang, de: source) != nil) }
    #expect(await modele.photo(2, de: source) == nil, "il n'y en a que deux")
    #expect(
        await serveur.photosLues == ["/uploads/tickets/1-0.jpg", "/uploads/tickets/1-1.jpg"],
        "deux photos, par leur chemin servi, lues une seule fois")
    await serveur.regler(lecture: .success(reste([5])))
    await modele.relire()
    #expect(await modele.photo(0, de: source) == nil, "l'élément parti, plus rien à lire")
    #expect(await serveur.photosLues.count == 2, "l'élément parti, sa copie aussi")
}

/// Une photo illisible ne décale ni n'empêche les autres, et se redemande à l'ouverture suivante (#928).
@MainActor
@Test func unePhotoIllisibleNEmportePasLesAutres() async throws {
    let serveur = ServeurFilSimule(lecture: .success(try FilSimule.fil(photos: [.paysage, .illisible, .portrait])))
    let modele = diffusion(serveur)
    await modele.relire()
    let source = SourcePhoto.element("ticket_ouvert:41")
    #expect(await modele.photo(0, de: source) != nil)
    #expect(await modele.photo(1, de: source) == nil)
    #expect(await modele.photo(2, de: source) != nil)
    _ = await modele.photo(1, de: source)
    #expect(await serveur.photosLues.filter { $0.contains("illisible") }.count == 2)
}

/// Le QR code porte l'adresse servie, sur le site de la résidence — relu par Core Image.
@MainActor
@Test func leQRCodePorteLAdresseDeLElement() throws {
    let modele = diffusion(ServeurFilSimule(lecture: .success(.vide)))
    let adresse = try #require(modele.adresse("/sondages/12"))
    #expect(adresse.absoluteString == "https://tilleuls.example.com/sondages/12")
    let image = try #require(CodeQR.image(adresse.absoluteString))
    let detecteur = try #require(
        CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
    let agrandie = CIImage(cgImage: image).transformed(by: CGAffineTransform(scaleX: 8, y: 8))
    let lus = detecteur.features(in: agrandie).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    #expect(lus == [adresse.absoluteString])
}

/// Le Fil simulé : les jeux de démo de l'iPhone, composés par la fonction du service réel —
/// tout ce que le compte voit (#443), le registre servi, les alertes non lues, la communauté
/// avec ses compteurs et l'auteur de l'annonce.
@Test func leFilSimuleSertLesJeuxDeDemoDeLIPhone() throws {
    let fil = try FilSimule.fil()
    #expect(fil.du(.urgent).map(\.id) == ["ticket_ouvert:41"])
    #expect(fil.du(.epingle).map(\.id) == ["publication:12", "point_conseil:2"])
    #expect(fil.elements.contains { $0.id == "ticket_mis_a_jour:44" }, "tout ce que le compte voit, plus le hall")
    #expect(fil.elements.first { $0.id == "ticket_ouvert:41" }?.photos.count == 4)
    #expect(fil.alertes.map(\.id) == [5, 4], "les deux alertes non lues de la cloche de démo")
    #expect(fil.communaute.sondage?.votants == 29)
    #expect(fil.communaute.idee?.soutiens == 18)
    #expect(fil.communaute.annonce?.prixCentimes == 18_000)
    #expect(fil.communaute.annonce?.auteur != nil, "l'auteur tel que le compte le lit")
    // Un dossier a la forme du serveur (#928) : l'événement d'un côté, son texte de l'autre.
    let dossiers = fil.elements.filter { CibleDuFil.typesDossier.contains($0.type) }
    #expect(!dossiers.isEmpty && dossiers.allSatisfy { $0.evenement == FilSimule.evenements[$0.type] })
    #expect(dossiers.allSatisfy { $0.detail != nil && $0.detail != $0.evenement })
    let sans = try FilSimule.fil(sans: [.urgence, .idee, .alertes])
    #expect(sans.du(.urgent).isEmpty && sans.communaute.idee == nil && sans.communaute.sondage != nil)
    #expect(sans.alertes.isEmpty)
}
