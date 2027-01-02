// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Une lecture dont l'échec ne doit pas emporter les autres d'un écran : il se garde, avec sa phrase, à la
/// place de ce qu'elle aurait lu. Écrite une fois pour Prestataires (#726) et pour « Ma résidence » (#936).
extension Result where Success: Sendable, Failure == ErreurService {
    static func tentee(_ appel: @Sendable () async throws -> Success) async -> Self {
        do { return .success(try await appel()) } catch { return .failure(ErreurService.depuis(error)) }
    }

    var erreur: ErreurService? { if case .failure(let erreur) = self { erreur } else { nil } }
}
