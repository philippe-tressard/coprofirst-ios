// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

/// La TV à la télécommande (#582) : le défilement d'une tuile ouverte, sans vue ni horloge, et le
/// retour à l'Accueil après l'inactivité.

@MainActor
private func defilement(parPages: Bool = false, contenu: CGFloat = 1_000, vue: CGFloat = 400) -> DefilementDeLecture {
    let modele = DefilementDeLecture(parPages: parPages, attendre: { _ in })
    modele.hauteurContenu = contenu
    modele.hauteurVue = vue
    return modele
}

/// Le texte défile seul, d'une seconde de glissement à chaque tic, jusqu'au bas — et s'y arrête.
@MainActor
@Test func leTexteDefileSeulJusquALaFinEtSArrete() {
    let modele = defilement()
    modele.tic()
    #expect(modele.decalage == CGFloat(RythmeTV.vitesseDefilement))
    for _ in 0..<100 { modele.tic() }
    #expect(modele.decalage == 600 && modele.aLaFin && modele.progression == 1)
}

/// Le mouvement réduit : une page à la fois, une ligne gardée en vue.
@MainActor
@Test func sousLeMouvementReduitLeTexteAvanceParPages() {
    let modele = defilement(parPages: true)
    modele.tic()
    #expect(modele.decalage == 340)
    #expect(modele.cadence == RythmeTV.pageReduite)
    modele.tic()
    #expect(modele.decalage == 600, "jamais plus loin que le bas")
}

/// Glisser fait défiler d'une demi-page et met en pause ; Lecture/Pause reprend ; le haut et le
/// bas bornent le décalage.
@MainActor
@Test func leGlisseMetEnPauseEtLectureReprend() {
    let modele = defilement()
    modele.deplacer(.bas)
    #expect(modele.decalage == 200 && modele.enPause)
    modele.tic()
    #expect(modele.decalage == 200, "en pause, rien ne bouge")
    modele.deplacer(.haut)
    modele.deplacer(.haut)
    #expect(modele.decalage == 0)
    modele.lirePause()
    #expect(!modele.enPause)
    modele.tic()
    #expect(modele.decalage > 0)
}

/// Tout lu, Lecture/Pause relit depuis le haut.
@MainActor
@Test func toutLuLecturePauseRepartDuHaut() {
    let modele = defilement()
    for _ in 0..<100 { modele.tic() }
    modele.lirePause()
    #expect(modele.decalage == 0 && !modele.enPause)
}

/// Un contenu qui tient dans la fenêtre ne défile pas, et se dit lu.
@MainActor
@Test func unTexteCourtNeDefilePas() {
    let modele = defilement(contenu: 300)
    modele.tic()
    #expect(modele.decalage == 0 && modele.aLaFin && !modele.enCours)
}

/// La boucle attend d'abord le temps de lire le titre, puis un tic par cadence.
@MainActor
@Test func laLectureAttendLeTitreAvantDeDefiler() async {
    let horloge = HorlogeSimulee()
    let modele = DefilementDeLecture(
        parPages: false,
        attendre: { duree in
            horloge.attendre(duree)
            if horloge.attentes.count == 3 { throw CancellationError() }
        })
    modele.hauteurContenu = 1_000
    modele.hauteurVue = 400
    await modele.defiler()
    #expect(horloge.attentes.first == RythmeTV.avantDefilement)
    #expect(modele.decalage == CGFloat(RythmeTV.vitesseDefilement) * 2)
}

/// Le carrousel est retenu tant que le focus y est, qu'une tuile est ouverte ou qu'un autre menu
/// est choisi ; l'inactivité ferme la tuile et revient à l'Accueil. Chaque geste compte.
@MainActor
@Test func laNavigationRetientLeCarrouselEtRevientALAccueil() {
    let navigation = NavigationTV()
    #expect(!navigation.carrouselRetenu)
    let gestes = navigation.gestes
    navigation.focusDansLeCarrousel = true
    #expect(navigation.carrouselRetenu && navigation.gestes > gestes)
    navigation.focusDansLeCarrousel = false
    navigation.ouvrir(.idee(IdeeALaUne(id: 3, titre: "Composteur", soutiens: 2, lien: "/communaute#idees")))
    #expect(navigation.carrouselRetenu)
    navigation.onglet = .reglages
    let retours = navigation.retours
    navigation.revenirALAccueil()
    #expect(navigation.tuileOuverte == nil && navigation.onglet == .accueil && !navigation.carrouselRetenu)
    #expect(navigation.retours > retours, "l'Accueil rend le focus à la première tuile : le carrousel repart")
}

/// Une tuile qui défile seule n'est pas inactive : l'Accueil ne la coupe pas ; en pause ou tout
/// lu, l'inactivité la referme.
@MainActor
@Test func lInactiviteNeCoupePasUneLectureQuiDefile() {
    let navigation = NavigationTV()
    navigation.ouvrir(.idee(IdeeALaUne(id: 3, titre: "Composteur", soutiens: 2, lien: "/communaute#idees")))
    navigation.lectureEnCours = true
    navigation.inactif()
    #expect(navigation.tuileOuverte != nil, "elle défile : on la lit")
    let gestes = navigation.gestes
    navigation.lectureEnCours = false
    #expect(navigation.gestes > gestes, "arrêtée, l'attente repart de là")
    navigation.inactif()
    #expect(navigation.tuileOuverte == nil)
}
