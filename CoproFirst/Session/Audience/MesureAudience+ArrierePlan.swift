// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import UIKit

extension MesureAudience {
    /// Le passage en arrière-plan de l'iPhone (le `visibilitychange` du site) : la file part,
    /// sous une tâche d'arrière-plan qu'iOS laisse finir.
    func viderEnArrierePlan() {
        guard !file.isEmpty else { return }
        let tache = TacheArrierePlan()
        tache.commencer()
        Task {
            await vider()
            tache.terminer()
        }
    }
}

/// Le temps qu'iOS accorde à un envoi commencé au passage en arrière-plan : terminé une
/// fois, à la fin de l'envoi ou à l'expiration du délai, au premier des deux.
@MainActor
private final class TacheArrierePlan {
    private var identifiant = UIBackgroundTaskIdentifier.invalid

    func commencer() {
        identifiant = UIApplication.shared.beginBackgroundTask(withName: "mesure-audience") { [weak self] in
            MainActor.assumeIsolated { self?.terminer() }
        }
    }

    func terminer() {
        guard identifiant != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifiant)
        identifiant = .invalid
    }
}
