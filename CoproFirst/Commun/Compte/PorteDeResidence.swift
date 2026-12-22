// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une PORTE de la résidence ouverte : tant que le compte servi porte un drapeau qui la ferme
/// (`ProfilResidence.porte`), `RacineView` n'ouvre que son contenu et la déconnexion,
/// confirmée comme ailleurs — le serveur refuse de toute façon le reste (403). Le mot de passe
/// temporaire (#377) et la passkey à enregistrer (#742) en sont deux, comme `PorteDeResidence`
/// de l'Android. Tirer vers le bas relit le compte : le drapeau tombé, la porte se lève.
struct PorteDeResidence<Contenu: View>: View {
    let installation: Installation
    @ViewBuilder let contenu: () -> Contenu
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var geste: GesteDeSortie?

    var body: some View {
        NavigationStack {
            contenu()
                .actualisable { await parcours.rafraichirProfil() }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Se déconnecter", role: .destructive) { geste = .deconnecter(installation) }
                            .accessibilityIdentifier("residence.deconnecter")
                    }
                }
        }
        .tint(palette.primary)
        .confirmationDeSortie($geste, parcours: parcours)
    }
}
