// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Passkeys » sous « Sécurité » (#814) : elles s'ajoutent et se retirent sur le site. Son Profil
/// s'ouvre DANS l'app, dans Safari (`PageWebView`), où iOS laisse créer une passkey — comme la porte
/// de l'administrateur (#742). L'app n'en crée aucune.
struct LignePasskeys: View {
    let installation: Installation
    @Environment(\.palette) private var palette
    @State private var site: PageWeb?

    var body: some View {
        Button {
            site = PageWeb(url: CheminDuSite.adresse(chemin: CheminDuSite.profil, sur: installation.adresse))
        } label: {
            Label(TextesLignePasskeys.titre, systemImage: "person.badge.key")
        }
        .gesteEnLigne()
        .listRowBackground(palette.surface)
        .accessibilityIdentifier("profil.passkeys")
        .sheet(item: $site) { page in SiteDeLaPasskey(url: page.url) }
    }
}

enum TextesLignePasskeys {
    static var titre: String { Langue.texte("Passkeys") }

    static var aide: String {
        Langue.texte("Les passkeys s’ajoutent et se retirent sur le site de la résidence, après vous y être connecté.")
    }
}
