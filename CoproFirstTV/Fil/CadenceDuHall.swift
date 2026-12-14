// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

/// Le rythme du Fil en tuiles (#429), sans horloge : à chaque appel, le prochain geste et
/// l'attente avant lui. La diffusion attend, fait le geste, redemande.
///
/// - Le carrousel avance d'un cran toutes les `RythmeTV.cran` ; la diffusion saute le cran
///   tant que la télécommande le retient (`DiffusionDuFil.carrouselRetenu`).
/// - Le Fil se relit toutes les `RythmeTV.relectureDuFil`.
///
/// Plus aucune tuile ne grandit seule (#582) : on ouvre une tuile d'un clic.
struct CadenceDuHall: Equatable {
    enum Geste: Equatable { case relire, cran }

    private var cran = RythmeTV.cran
    private var relecture = RythmeTV.relectureDuFil

    /// Le prochain geste et l'attente avant lui ; les échéances qui courent avancent d'autant.
    /// À égalité, la relecture passe d'abord.
    mutating func prochain() -> (Geste, Duration) {
        let geste: Geste = relecture <= cran ? .relire : .cran
        let attente = min(relecture, cran)
        relecture -= attente
        cran -= attente
        switch geste {
        case .relire: relecture = RythmeTV.relectureDuFil
        case .cran: cran = RythmeTV.cran
        }
        return (geste, attente)
    }
}
