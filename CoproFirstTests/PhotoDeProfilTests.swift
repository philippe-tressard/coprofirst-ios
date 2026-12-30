// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ImageIO
import Testing
import UIKit
import UniformTypeIdentifiers

@testable import CoproFirst

/// La photo de profil (#893) : ce qui part du téléphone, et ce que l'envoi laisse voir.

/// Un JPEG de 2000 × 1000 pixels, couché (orientation 6), avec lieu, date et appareil.
private func photoBavarde() throws -> Data {
    let dessin = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000), format: {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return format
    }()).image { contexte in
        UIColor.systemTeal.setFill()
        contexte.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
    }
    let sortie = NSMutableData()
    let destination = try #require(
        CGImageDestinationCreateWithData(sortie, UTType.jpeg.identifier as CFString, 1, nil))
    let proprietes: [CFString: Any] = [
        kCGImagePropertyOrientation: 6,
        kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 48.85, kCGImagePropertyGPSLatitudeRef: "N"],
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:30 09:00:00"],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "Téléphone d'essai"],
    ]
    CGImageDestinationAddImage(destination, try #require(dessin.cgImage), proprietes as CFDictionary)
    #expect(CGImageDestinationFinalize(destination))
    return sortie as Data
}

private func proprietes(_ jpeg: Data) throws -> [CFString: Any] {
    let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
    return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
}

@Test func laPhotoPartRedresseeReduiteEtSansLieuNiDateNiAppareil() throws {
    let entree = try photoBavarde()
    #expect(try proprietes(entree)[kCGImagePropertyGPSDictionary] != nil, "l'entrée en porte bien un")

    let lu = try proprietes(try #require(PhotoAEnvoyer.preparer(entree)))

    // Couchée par son orientation : redressée, elle est plus haute que large.
    #expect(lu[kCGImagePropertyPixelWidth] as? Int == 400)
    #expect(lu[kCGImagePropertyPixelHeight] as? Int == 800)
    #expect((lu[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
    #expect(lu[kCGImagePropertyGPSDictionary] == nil)
    let exif = lu[kCGImagePropertyExifDictionary] as? [CFString: Any]
    #expect(exif?[kCGImagePropertyExifDateTimeOriginal] == nil)
    let tiff = lu[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
    #expect(tiff?[kCGImagePropertyTIFFModel] == nil)
}

@Test func desOctetsQuiNeSontPasUneImageNePartentPas() {
    #expect(PhotoAEnvoyer.preparer(Data("un texte".utf8)) == nil)
}

@MainActor
@Test func unEnvoiAccepteOuRefuseSeLit() async {
    let accepte = EnvoiDePhoto(jpeg: Data("a".utf8))
    #expect(await accepte.envoyer { _ in })
    #expect(accepte.parti)
    #expect(accepte.echec == nil)

    let refuse = EnvoiDePhoto(jpeg: Data("b".utf8))
    let refus = ErreurService.refus(.init(phrase: "Image trop grande."))
    #expect(await refuse.envoyer { _ in throw refus } == false)
    #expect(refuse.echec == "Image trop grande.")
    #expect(refuse.aRefaire)
    refuse.illisible()
    #expect(!refuse.aRefaire, "« Réessayer » enverrait la photo d'avant")
    #expect(refuse.jpeg == Data("b".utf8), "la photo choisie reste")
    refuse.choisir(Data("c".utf8))
    #expect(refuse.echec == nil)

    let sansReseau = EnvoiDePhoto(jpeg: Data("d".utf8))
    #expect(await sansReseau.envoyer { _ in throw ErreurService.injoignable } == false)
    #expect(sansReseau.echec == ErreurService.injoignable.phrase)
}

@MainActor
@Test(.timeLimit(.minutes(1))) func unEnvoiAbandonneNeDitNiReussiteNiEchec() async throws {
    let envoi = EnvoiDePhoto(jpeg: Data("a".utf8))
    let resultat = Task { await envoi.envoyer { _ in try await Task.sleep(for: .seconds(30)) } }
    while !envoi.enCours { await Task.yield() }
    envoi.abandonner()

    #expect(await resultat.value == false)
    #expect(envoi.echec == nil)
    #expect(!envoi.enCours)
    #expect(envoi.parti, "le compte se relit : le serveur a pu la garder")
}

@Test func chaqueEnvoiSimuleDonneUneAdresseNeuveEtUnRefusNeChangeRien() async throws {
    let service = ServiceSimule(delai: .milliseconds(1))
    service.delaiPhoto = .milliseconds(1)
    let residence = ServiceSimule.residence
    #expect(try await service.compte(residence).photo == nil)

    try await service.changerPhoto(Data("a".utf8), dans: residence)
    let premiere = try await service.compte(residence).photo
    try await service.changerPhoto(Data("b".utf8), dans: residence)
    let seconde = try await service.compte(residence).photo
    #expect(premiere != nil && premiere != seconde)

    service.photoRefusee = true
    await #expect(throws: ErreurService.self) { try await service.changerPhoto(Data("c".utf8), dans: residence) }
    #expect(try await service.compte(residence).photo == seconde)
}

@Test func leRetraitSimuleOteLaPhotoEtUnRefusLaGarde() async throws {
    let service = ServiceSimule(delai: .milliseconds(1))
    service.delaiPhoto = .milliseconds(1)
    let residence = ServiceSimule.residence
    try await service.changerPhoto(Data("a".utf8), dans: residence)
    let photo = try await service.compte(residence).photo

    service.photoRefusee = true
    await #expect(throws: ErreurService.self) { try await service.retirerPhoto(dans: residence) }
    #expect(try await service.compte(residence).photo == photo)

    service.photoRefusee = false
    try await service.retirerPhoto(dans: residence)
    #expect(try await service.compte(residence).photo == nil)
}

@MainActor
@Test(.timeLimit(.minutes(1))) func seulLeDernierChoixDePhotoAboutit() async throws {
    let lecture = LectureDePhoto()
    let image = try photoBavarde()
    var abouties: [String] = []
    let lente = lecture.lire(
        {
            try? await Task.sleep(for: .seconds(30))
            return image
        }, choisie: { _ in abouties.append("lente") }, illisible: { abouties.append("lente illisible") })
    #expect(lecture.enCours)
    let derniere = lecture.lire(
        { image }, choisie: { _ in abouties.append("dernière") }, illisible: { abouties.append("illisible") })

    await lente.value
    await derniere.value
    #expect(abouties == ["dernière"])
    #expect(!lecture.enCours)

    let abandonnee = lecture.lire(
        { image }, choisie: { _ in abouties.append("abandonnée") }, illisible: { abouties.append("illisible") })
    lecture.abandonner()
    await abandonnee.value
    #expect(abouties == ["dernière"])
    #expect(!lecture.enCours)
}
