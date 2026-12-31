// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// Les photos d'une tuile ouverte, en rangée (#928) : leurs places, et leur défilement à la suite du
/// texte — sans vue ni horloge.

private let paysage: CGFloat = 4 / 3
private let portrait: CGFloat = 3 / 4

/// Une rangée dont chaque photo a répondu ; `nil`, elle ne se lit pas.
private func rangee(_ proportions: [CGFloat?], vue: CGFloat = 1_276) -> RangeeDePhotos {
    var rangee = RangeeDePhotos(nombre: proportions.count, joint: 24)
    rangee.largeurVue = vue
    for (rang, proportion) in proportions.enumerated() { rangee.recevoir(rang, proportion: proportion) }
    return rangee
}

/// Une tuile ouverte : `contenu` points de haut dans une fenêtre de 900, et ses photos.
@MainActor
private func lecture(
    _ photos: RangeeDePhotos, contenu: CGFloat = 1_000, parPages: Bool = false
) -> DefilementDeLecture {
    let modele = DefilementDeLecture(parPages: parPages, photos: photos.nombre, attendre: { _ in })
    modele.hauteurContenu = contenu
    modele.hauteurVue = 900
    modele.photos = photos
    return modele
}

// MARK: - La rangée

/// Une photo seule, ou deux en paysage : tout tient, rien ne défile.
@Test(arguments: [[paysage], [portrait], [paysage, paysage], [portrait, portrait, portrait]])
func unePetiteRangeeTientSansDefiler(proportions: [CGFloat]) {
    let rangee = rangee(proportions)
    #expect(!rangee.defile && rangee.aLaFin)
    #expect(rangee.entieres == 0...(proportions.count - 1))
}

/// À hauteur fixe, chaque photo garde ses proportions ; un panorama se borne à la fenêtre, pour se
/// voir entier.
@Test func chaquePhotoGardeSesProportionsEtResteEntiere() {
    let rangee = rangee([paysage, portrait, 4])
    #expect(rangee.largeurs == [rangee.hauteur * paysage, rangee.hauteur * portrait, 1_276])
}

/// ← → d'une photo à l'autre, chacune au bord gauche ; la dernière au bord droit, jamais plus loin.
@Test func leGlissePasseDUnePhotoALAutre() {
    var rangee = rangee([paysage, portrait, paysage, portrait, paysage, portrait])
    let pas = rangee.largeurs.map { $0 + 24 }
    rangee.suivante()
    #expect(rangee.decalage == pas[0] && rangee.entieres?.lowerBound == 1)
    rangee.suivante()
    #expect(rangee.decalage == pas[0] + pas[1])
    rangee.precedente()
    #expect(rangee.decalage == pas[0])
    for _ in 0..<10 { rangee.suivante() }
    #expect(rangee.aLaFin && rangee.decalage == rangee.decalageMax && rangee.entieres?.upperBound == 5)
    for _ in 0..<10 { rangee.precedente() }
    #expect(rangee.decalage == 0)
}

/// Le mouvement réduit : page après page, CHAQUE photo se voit entière au moins une fois.
@Test(arguments: [
    [paysage, portrait, paysage, portrait, paysage, portrait], [portrait, paysage, paysage, paysage, portrait],
    [paysage, 4, portrait, 4], [4, 4],
])
func parPagesChaquePhotoSeVoitEntiere(proportions: [CGFloat]) {
    var rangee = rangee(proportions)
    var vues = Set(rangee.entieres.map(Array.init) ?? [])
    var pages = 0
    while !rangee.aLaFin, pages < 20 {
        rangee.pageSuivante()
        vues.formUnion(rangee.entieres.map(Array.init) ?? [])
        pages += 1
    }
    #expect(rangee.aLaFin && vues == Set(proportions.indices))
}

/// Une photo illisible garde sa place et ne bloque pas la lecture ; des photos plus étroites que
/// leur place d'attente ne laissent pas la rangée au-delà de sa fin.
@Test func uneIllisibleRepondEtLeDecalageResteBorne() {
    var rangee = RangeeDePhotos(nombre: 3, joint: 24)
    rangee.largeurVue = 1_276
    #expect(rangee.enChargement && rangee.defile, "trois places de paysage")
    rangee.suivante()
    rangee.recevoir(0, proportion: nil)
    #expect(rangee.enChargement && rangee.largeurs[0] == rangee.hauteur * RangeeDePhotos.proportionParDefaut)
    rangee.recevoir(1, proportion: portrait)
    rangee.recevoir(2, proportion: portrait)
    #expect(!rangee.enChargement && rangee.decalage <= rangee.decalageMax)
}

// MARK: - Après le texte

/// Le texte d'abord, puis les photos ; « Tout est lu » attend la dernière, et la tuile défile encore
/// d'ici là : l'inactivité ne la referme pas.
@MainActor
@Test func lesPhotosDefilentApresLeTexteJusquALaDerniere() {
    let modele = lecture(rangee([paysage, paysage, paysage, paysage]))
    var precedente = modele.progression
    while !modele.enBas {
        modele.tic()
        #expect(modele.photos.decalage == 0, "le texte d'abord")
    }
    #expect(modele.enCours && !modele.aLaFin && modele.progression < 1)
    modele.tic()
    #expect(modele.photos.decalage == CGFloat(RythmeTV.vitessePhotos))
    for _ in 0..<100 where !modele.aLaFin {
        #expect(modele.enCours && modele.progression >= precedente)
        precedente = modele.progression
        modele.tic()
    }
    #expect(modele.aLaFin && !modele.enCours && modele.progression == 1)
    #expect(modele.photos.entieres?.upperBound == 3, "la dernière photo est vue")
}

/// Un texte court (une petite annonce) : la rangée défile quand même, et Lecture/Pause relit tout.
@MainActor
@Test func unTexteCourtLaisseDefilerSesPhotosEtSeRelit() {
    let modele = lecture(rangee([paysage, paysage, paysage]), contenu: 700)
    #expect(!modele.aLaFin && modele.progression == 0)
    for _ in 0..<100 { modele.tic() }
    #expect(modele.aLaFin)
    modele.lirePause()
    #expect(modele.photos.decalage == 0 && !modele.enPause && modele.enCours)
}

/// Tant qu'une photo n'a pas répondu, rien n'est « lu » ; répondues et toutes à l'écran, si.
@MainActor
@Test func pendantLeChargementRienNEstLu() {
    var photos = RangeeDePhotos(nombre: 2, joint: 24)
    photos.largeurVue = 1_276
    let modele = lecture(photos, contenu: 700)
    modele.tic()
    #expect(!modele.aLaFin && modele.enCours && modele.progression == 0)
    modele.photos.recevoir(0, proportion: paysage)
    modele.photos.recevoir(1, proportion: nil)
    #expect(modele.aLaFin && modele.progression == 1)
}

/// → amène d'abord la rangée à l'écran, puis passe d'une photo à l'autre ; chaque geste met en pause,
/// et Lecture reprend de là.
@MainActor
@Test func leGlisseDeCoteAmeneLaRangeePuisLaParcourt() {
    let modele = lecture(rangee([paysage, paysage, paysage, paysage]))
    #expect(modele.photosVues == nil, "la rangée n'est pas encore à l'écran")
    modele.deplacer(.droite)
    #expect(modele.enBas && modele.photos.decalage == 0 && modele.enPause)
    #expect(modele.photosVues == EcranDeHall.photosVues(0...1, sur: 4))
    modele.deplacer(.droite)
    #expect(modele.photosVues == EcranDeHall.photosVues(1...2, sur: 4))
    modele.tic()
    #expect(modele.photosVues == EcranDeHall.photosVues(1...2, sur: 4), "en pause, rien ne bouge")
    modele.deplacer(.gauche)
    #expect(modele.photos.decalage == 0)
    modele.lirePause()
    modele.tic()
    #expect(modele.photos.decalage > 0)
}

/// ← → sans rien à montrer de plus ne met pas en pause : pas de photo, ou une rangée qui tient.
@MainActor
@Test func unGlisseDeCoteSansEffetNArretePasLaLecture() {
    let sansPhoto = lecture(RangeeDePhotos(nombre: 0))
    sansPhoto.deplacer(.droite)
    #expect(!sansPhoto.enPause && sansPhoto.decalage == 0)
    let auDebut = lecture(rangee([paysage, paysage, paysage]))
    auDebut.deplacer(.gauche)
    #expect(!auDebut.enPause && auDebut.decalage == 0, "← ne saute pas le texte")
    let tient = lecture(rangee([paysage]), contenu: 700)
    tient.deplacer(.droite)
    #expect(!tient.enPause && tient.photosVues == nil, "tout est à l'écran : VoiceOver dit leur nombre")
}

/// Le mouvement réduit : la rangée avance d'une page à la fois, après le texte.
@MainActor
@Test func sousLeMouvementReduitLesPhotosAvancentParPages() {
    let modele = lecture(rangee([paysage, paysage, paysage, paysage, paysage]), parPages: true)
    modele.tic()
    #expect(modele.enBas && modele.photos.decalage == 0)
    modele.tic()
    #expect(modele.photos.entieres == 2...3)
    modele.tic()
    #expect(modele.aLaFin)
}

/// Les photos que l'ouverture montre : celles d'une carte, d'une urgence, d'une annonce ; aucune
/// pour une tuile sans photo.
@Test func lesPhotosDUneTuile() {
    #expect(TuileDuHall.urgence(elementDuHall(1, .urgent, photos: 2)).photos?.nombre == 2)
    #expect(TuileDuHall.carte(elementDuHall(1, .fil, photos: 6)).photos?.source == .element("ticket_ouvert:1"))
    #expect(TuileDuHall.carte(elementDuHall(1, .fil)).photos == nil)
    #expect(TuileDuHall.epingles([elementDuHall(1, .epingle, photos: 2)]).photos == nil)
}
