// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation

/// Où en est la télécommande (#582) : le menu choisi dans la barre du haut, la tuile ouverte —
/// et le dernier geste. Deux minutes sans geste, et l'écran revient à l'Accueil, tuile fermée :
/// la TV redevient le panneau de la résidence, et son carrousel repart. Sur tvOS, quelque
/// chose a toujours le focus : un geste, c'est un focus qui change ou un appui, signalés ici, en
/// un seul lieu (`geste()`).
@MainActor @Observable
final class NavigationTV {
    /// Les menus de la barre du haut, dans leur ordre (la maquette de #582).
    enum Onglet: String, CaseIterable, Hashable, Sendable {
        case accueil, alertes, fil, communaute, reglages
    }

    var onglet: Onglet = .accueil {
        didSet { if onglet != oldValue { geste() } }
    }
    /// La tuile ouverte en plein écran, ou aucune.
    private(set) var tuileOuverte: TuileDuHall?
    /// Le focus est dans le carrousel « Et aussi » : il suit le glissé, il n'avance plus seul.
    var focusDansLeCarrousel = false {
        didSet { if focusDansLeCarrousel != oldValue { geste() } }
    }
    /// Une tuile ouverte défile seule : on la lit, l'inactivité ne compte pas. Arrêtée (en pause,
    /// ou tout lu), l'attente repart de là.
    var lectureEnCours = false {
        didSet { if lectureEnCours != oldValue { geste() } }
    }
    /// Croît à chaque retour à l'Accueil par l'inactivité : l'Accueil y rend le focus à la première
    /// tuile — laissé sur une carte, il retiendrait le carrousel pour toujours.
    private(set) var retours = 0
    /// Croît à chaque geste : l'attente de l'inactivité repart de zéro (`.task(id:)`).
    private(set) var gestes = 0

    /// Le carrousel ne défile seul que si personne ne s'en sert ni ne lit par-dessus.
    var carrouselRetenu: Bool { focusDansLeCarrousel || tuileOuverte != nil || onglet != .accueil }

    func geste() { gestes &+= 1 }

    func ouvrir(_ tuile: TuileDuHall) {
        tuileOuverte = tuile
        geste()
    }

    func fermer() {
        tuileOuverte = nil
        geste()
    }

    /// Deux minutes sans geste : l'Accueil revient — sauf pendant qu'une tuile défile seule.
    func inactif() {
        guard !(lectureEnCours && tuileOuverte != nil) else { return }
        revenirALAccueil()
    }

    /// L'inactivité : la tuile se ferme, l'Accueil revient.
    func revenirALAccueil() {
        tuileOuverte = nil
        if onglet != .accueil { onglet = .accueil }
        retours &+= 1
    }
}
