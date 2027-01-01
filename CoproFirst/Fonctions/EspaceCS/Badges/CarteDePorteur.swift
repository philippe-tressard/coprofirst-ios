// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un porteur, son nom et le nombre d'accès qu'il détient ; dépliée, ses badges puis ses télécommandes d'un
/// seul tenant — aucun second pliage par type : « pour tout voir » (arbitrage n° 139 du site, #929). Sous
/// « Porteur non renseigné », un accès ne redit pas le tiret servi : sa ligne l'a déjà dit en clair (#937).
struct CarteDePorteur: View {
    let groupe: GroupeDuParc
    let pli: Pliage

    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 12) {
                EnTetePliee(titre: groupe.titre, police: .headline, pli: pli) { EmptyView() }
                    .accessibilityAddTraits(.isHeader)
                if pli.ouvert {
                    ForEach(groupe.acces) { acces in
                        Divider()
                        ContenuAccesDuParc(acces: acces, avecPorteur: groupe.nomme)
                            .accessibilityIdentifier("cs.badge.\(acces.id)")
                    }
                }
            }
        }
    }
}
