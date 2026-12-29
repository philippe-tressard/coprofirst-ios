// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une PORTE de la résidence ouverte : tant que le compte servi porte un drapeau qui la ferme
/// (`ProfilResidence.porte`), `RacineView` n'ouvre que son contenu et la déconnexion,
/// confirmée comme ailleurs — le serveur refuse de toute façon le reste (403). Le mot de passe
/// temporaire (#377) et la passkey à enregistrer (#742) en sont deux, comme `PorteDeResidence`
/// de l'Android. Son apparition et « tirer vers le bas » relisent le compte : le drapeau tombé,
/// la porte se lève.
struct PorteDeResidence<Contenu: View>: View {
    let installation: Installation
    /// La porte que le serveur ne tient pas (#868) se remet : « Plus tard » tient la place de « Se
    /// déconnecter », comme au site.
    var plusTard: (() -> Void)?
    @ViewBuilder let contenu: () -> Contenu
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var geste: GesteDeSortie?

    var body: some View {
        NavigationStack {
            contenu()
                .barreDeFeuille()
                .voileEnDefilant()
                .actualisable { await parcours.rafraichirProfil() }
                // Rouverte sur la porte (Face ID, une résidence gardée), le compte se relit : le
                // drapeau a pu tomber ailleurs — la passkey enregistrée depuis un ordinateur (#742).
                // Le reste de l'app ne le relit pas : `OngletsView` n'est pas monté derrière une porte.
                .task { await parcours.rafraichirProfil() }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        if let plusTard {
                            Button("Plus tard", action: plusTard)
                                .accessibilityIdentifier("residence.plusTard")
                        } else {
                            Button("Se déconnecter", role: .destructive) { geste = .deconnecter(installation) }
                                .accessibilityIdentifier("residence.deconnecter")
                        }
                    }
                }
        }
        .tint(palette.primary)
        .confirmationDeSortie($geste, parcours: parcours)
    }
}
