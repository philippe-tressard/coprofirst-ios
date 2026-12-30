// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La photo d'une personne, ronde, ou ses initiales (`Avatar.svelte`) : l'annuaire et le Profil.
struct AvatarPersonne: View {
    let photo: String?
    let initiales: String
    let installation: Installation
    let cote: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            if let photo, !photo.isEmpty {
                PhotoProtegee(chemin: photo, installation: installation)
            } else {
                Text(initiales)
                    .font(.headline)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(palette.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.primaryLight)
            }
        }
        .frame(width: cote, height: cote)
        .clipShape(.circle)
    }

    /// `nonisolated` : l'annuaire la lit hors du fil principal, où un statique de `View` arrête l'app.
    nonisolated static func initiales(_ prenom: String?, _ nom: String?) -> String {
        [prenom, nom].compactMap { $0?.first }.map(String.init).joined().uppercased()
    }
}
