// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La PORTE d'un compte au mot de passe temporaire (#377, coprofirst#3019) : les deux
/// comptes initiaux d'une installation neuve. Tant que le compte servi porte
/// `mot_de_passe_a_changer`, `RacineView` n'ouvre que cet écran — le serveur refuse de
/// toute façon les autres routes (403, `TablesProfil.motifMotDePasseAChanger`). Le
/// formulaire est celui du Profil (`MotDePasseView`), dans le cadre commun des portes
/// (`PorteDeResidence`) : la déconnexion reste à un toucher.
struct MotDePasseTemporaireView: View {
    let installation: Installation

    /// Changé, mais le compte n'a pas encore été relu (réseau) : tirer vers le bas le relit.
    static var nonRelu: String {
        Langue.texte(
            "Votre mot de passe est changé. La résidence n'a pas pu être relue : tirez vers le bas pour l'ouvrir.")
    }

    var body: some View {
        PorteDeResidence(installation: installation) {
            MotDePasseView(installation: installation, temporaire: true)
        }
    }
}
