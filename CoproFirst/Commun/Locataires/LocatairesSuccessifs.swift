// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « 👥 Locataires successifs, par lot », aux Archives des Baux (`LocatairesSuccessifs.svelte`, coprofirst#4323,
/// #887) : une carte par lot, du locataire en place au plus ancien. Celui qui louait sans bail y est aussi.
struct LocatairesSuccessifs: View {
    let service: any ServiceLocatairesDUnLot
    let installation: Installation
    /// Quand elle change, la liste se relit.
    let version: AnyHashable
    @Environment(\.palette) private var palette

    var body: some View {
        HistoriquesRanges(
            titre: TextesLocatairesDUnLot.successifs, illisible: TextesLocatairesDUnLot.successifsIllisibles,
            identifiant: "baux.successifs", version: version,
            charger: {
                try await service.locatairesSuccessifs(installation).map { lot in
                    HistoriqueRange(id: String(lot.id), titre: lot.lot, lignes: lot.locataires)
                }
            },
            rangee: { passage in
                Text(verbatim: TextesLocatairesDUnLot.passage(passage))
                    .font(.subheadline)
                    .foregroundStyle(palette.text)
            })
    }
}
