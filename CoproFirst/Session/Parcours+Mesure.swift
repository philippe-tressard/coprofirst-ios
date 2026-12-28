// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Parcours {
    /// La réponse à la question de la mesure d'audience (coprofirst#4226, #858). L'envoi se coupe AVANT et
    /// la file se JETTE : une page vue sans accord partirait sinon après un « Oui », et porterait le compte.
    func repondreMesure(_ accepte: Bool, dans installation: Installation) async throws {
        audience.suspendue = true
        audience.oublier()
        defer { audience.suspendue = false }
        try await serviceProfil.refuserTelemetrie(!accepte, dans: installation)
        // La réponse se note sans attendre la relecture, qui peut manquer.
        if ouverte?.adresse == installation.adresse, var profil = ouverteAJour?.profil {
            profil.refusMesure = !accepte
            profil.mesureADemander = false
            connues.noter(profil, pour: installation)
        }
        await rafraichirProfil()
    }
}
