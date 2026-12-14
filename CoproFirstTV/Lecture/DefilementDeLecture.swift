// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import CoreGraphics
import Observation

/// Le défilement d'une tuile ouverte (#582) : le texte, puis les photos, passent seuls sous les
/// yeux, lentement, et s'arrêtent à la fin. Un `ScrollView` de tvOS ne défile qu'en suivant le
/// focus : ici, le décalage se calcule, sans vue ni horloge — la lecture l'attend
/// (`attendre`, injectée, comme `DiffusionDuFil`), les tests aussi.
///
/// - Glisser ↑ ↓ : une demi-page à la main, et le défilement automatique se met en pause.
/// - Lecture/Pause : l'arrête ou le reprend ; repris à la fin, il repart du haut.
/// - Mouvement réduit : une page entière à la fois, sans glissement (`parPages`).
@MainActor @Observable
final class DefilementDeLecture {
    enum Sens { case haut, bas }

    /// La hauteur du contenu entier, et celle de la fenêtre qui le montre.
    var hauteurContenu: CGFloat = 0
    var hauteurVue: CGFloat = 0
    private(set) var decalage: CGFloat = 0
    private(set) var enPause = false
    /// Une page à la fois (le mouvement réduit), plutôt qu'un glissement continu.
    let parPages: Bool
    private let attendre: @Sendable (Duration) async throws -> Void

    init(
        parPages: Bool,
        attendre: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.parPages = parPages
        self.attendre = attendre
    }

    /// Le plus grand décalage : le bas du contenu au bas de la fenêtre.
    var decalageMax: CGFloat { max(0, hauteurContenu - hauteurVue) }
    var aLaFin: Bool { decalage >= decalageMax }
    /// Le texte défile seul : ni en pause, ni tout lu.
    var enCours: Bool { !enPause && !aLaFin }
    /// La part lue, de 0 à 1 : la barre de progression.
    var progression: Double { decalageMax > 0 ? Double(decalage / decalageMax) : 1 }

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

    /// Un pas de plus, sauf en pause ou à la fin.
    func tic() {
        guard !enPause, !aLaFin else { return }
        decalage = min(decalage + pas, decalageMax)
    }

    /// Le glissé de la télécommande : une demi-page, et la pause.
    func deplacer(_ sens: Sens) {
        enPause = true
        let demiPage = max(hauteurVue / 2, 1)
        decalage = min(max(decalage + (sens == .bas ? demiPage : -demiPage), 0), decalageMax)
    }

    /// Lecture/Pause : tout est lu, la lecture repart du haut ; sinon, pause ou reprise.
    func lirePause() {
        if aLaFin, decalageMax > 0 {
            decalage = 0
            enPause = false
        } else {
            enPause.toggle()
        }
    }
}
