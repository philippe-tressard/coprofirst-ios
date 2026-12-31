// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Observation

/// Le défilement d'une tuile ouverte (#582) : le texte passe seul sous les yeux, lentement, puis la
/// rangée de ses photos (#928), et tout s'arrête à la fin. Un `ScrollView` de tvOS ne défile qu'en
/// suivant le focus : ici, le décalage se calcule, sans vue ni horloge — la lecture l'attend
/// (`attendre`, injectée, comme `DiffusionDuFil`), les tests aussi.
///
/// - Le texte d'abord : la rangée, au bas du contenu, n'avance qu'une fois entière à l'écran, et
///   quand toutes ses photos ont répondu. « Tout est lu » attend la dernière.
/// - Glisser ↑ ↓ : une demi-page à la main, et le défilement automatique se met en pause.
/// - Glisser ← → : une photo à la main, et la pause ; la rangée pas encore à l'écran y vient d'abord.
/// - Lecture/Pause : l'arrête ou le reprend ; repris à la fin, il repart du haut.
/// - Mouvement réduit : une page entière à la fois, sans glissement (`parPages`).
@MainActor @Observable
final class DefilementDeLecture {
    enum Sens { case haut, bas, gauche, droite }

    /// La hauteur du contenu entier, et celle de la fenêtre qui le montre.
    var hauteurContenu: CGFloat = 0
    var hauteurVue: CGFloat = 0
    private(set) var decalage: CGFloat = 0
    private(set) var enPause = false
    /// La rangée de photos, vide pour une tuile qui n'en a pas.
    var photos: RangeeDePhotos
    /// Une page à la fois (le mouvement réduit), plutôt qu'un glissement continu.
    let parPages: Bool
    private let attendre: @Sendable (Duration) async throws -> Void

    init(
        parPages: Bool, photos nombre: Int = 0,
        attendre: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.parPages = parPages
        photos = RangeeDePhotos(nombre: nombre)
        self.attendre = attendre
    }

    /// Le plus grand décalage : le bas du contenu au bas de la fenêtre.
    var decalageMax: CGFloat { max(0, hauteurContenu - hauteurVue) }
    /// Le bas du contenu est à l'écran : la rangée de photos aussi, entière.
    var enBas: Bool { decalage >= decalageMax }
    var aLaFin: Bool { enBas && photos.aLaFin && !photos.enChargement }
    /// La tuile défile seule : ni en pause, ni tout lu.
    var enCours: Bool { !enPause && !aLaFin }
    /// Ce qu'il y a à faire défiler, le texte puis la rangée.
    private var course: CGFloat { decalageMax + photos.decalageMax }
    /// La part lue, de 0 à 1 : la barre de progression.
    var progression: Double {
        guard course > 0 else { return aLaFin ? 1 : 0 }
        return Double((min(decalage, decalageMax) + photos.decalage) / course)
    }

    /// Le pas d'un tic : une seconde de glissement, ou une page moins une ligne gardée en vue.
    private var pas: CGFloat {
        parPages ? max(hauteurVue * 0.85, 1) : CGFloat(RythmeTV.vitesseDefilement)
    }
    /// L'attente entre deux tics : la durée du glissement, ou celle d'une page lue.
    var cadence: Duration { parPages ? RythmeTV.pageReduite : .seconds(1) }

    /// Le temps de lire le titre, puis un tic après l'autre jusqu'à l'arrêt de la tâche.
    func defiler() async {
        do { try await attendre(RythmeTV.avantDefilement) } catch { return }
        while true {
            tic()
            do { try await attendre(cadence) } catch { return }
        }
    }

    /// Un pas de plus, sauf en pause ou à la fin : le texte jusqu'en bas, puis les photos.
    func tic() {
        guard enCours else { return }
        if !enBas {
            decalage = min(decalage + pas, decalageMax)
        } else if !photos.enChargement {
            if parPages { photos.pageSuivante() } else { photos.glisser(CGFloat(RythmeTV.vitessePhotos)) }
        }
    }

    /// Le glissé de la télécommande : une demi-page ou une photo, et la pause.
    func deplacer(_ sens: Sens) {
        switch sens {
        case .haut, .bas:
            enPause = true
            let demiPage = max(hauteurVue / 2, 1)
            decalage = min(max(decalage + (sens == .bas ? demiPage : -demiPage), 0), decalageMax)
        case .gauche, .droite: deplacerLesPhotos(sens)
        }
    }

    /// ← → : sans photo, ou quand il n'y a rien à montrer de plus de ce côté, rien ne change — un
    /// glissé pour rien n'arrête pas la lecture.
    private func deplacerLesPhotos(_ sens: Sens) {
        guard photos.nombre > 0 else { return }
        if !enBas {
            guard sens == .droite || photos.decalage > 0 else { return }
            decalage = decalageMax
        } else if sens == .droite {
            guard !photos.aLaFin else { return }
            photos.suivante()
        } else {
            guard photos.decalage > 0 else { return }
            photos.precedente()
        }
        enPause = true
    }

    /// Lecture/Pause : tout est lu, la lecture repart du haut ; sinon, pause ou reprise.
    func lirePause() {
        if aLaFin, course > 0 {
            decalage = 0
            photos.revenirAuDebut()
            enPause = false
        } else {
            enPause.toggle()
        }
    }

    /// Les photos entières à l'écran, dites à VoiceOver quand la rangée ne les montre pas toutes ;
    /// `nil` tant qu'elle n'y est pas.
    var photosVues: String? {
        guard enBas, photos.defile, let entieres = photos.entieres else { return nil }
        return EcranDeHall.photosVues(entieres, sur: photos.nombre)
    }
}
