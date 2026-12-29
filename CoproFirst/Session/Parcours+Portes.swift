// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Parcours {
    /// La porte de la résidence ouverte : celles que le compte servi impose d'abord, puis la revue des
    /// moyens d'entrer (#868), qui se remet.
    var porteDuCompte: PorteDuCompte? {
        guard let ouverte else { return nil }
        return ouverteAJour?.profil?.porte ?? (moyensARevoir == ouverte.adresse ? .moyens : nil)
    }

    /// La revue répondue : le compte relu se note, la porte se lève.
    func moyensRepondus(_ profil: ProfilResidence, dans installation: Installation) {
        guard ouverte?.adresse == installation.adresse else { return }
        connues.noter(profil, pour: installation)
        moyensARevoir = nil
        avisDesPortes.dire(TextesMoyens.enregistrees)
    }
}
