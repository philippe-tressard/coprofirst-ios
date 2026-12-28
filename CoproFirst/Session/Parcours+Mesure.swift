// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Parcours {
    /// La question se pose-t-elle à l'ouverture ? Compte lu à l'instant et sans réponse, en ligne, et pas déjà
    /// fermée — ni écartée par ce qui a ouvert l'app (`suivreDeDehors`). Après « Ouvrir avec Face ID ? », une
    /// seule feuille à la fois.
    func mesureAPoser(_ installation: Installation) -> Bool {
        !proposerFaceID && consultation == nil && mesureFermee != installation.adresse
            && mesureLue == installation.adresse && ouverteAJour?.profil?.mesureADemander == true
    }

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
