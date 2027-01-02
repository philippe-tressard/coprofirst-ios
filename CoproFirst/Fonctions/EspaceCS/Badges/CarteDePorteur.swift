// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un porteur, son nom et le nombre d'accès qu'il détient ; dépliée, ses badges puis ses télécommandes d'un
/// seul tenant — aucun second pliage par type : « pour tout voir » (arbitrage n° 139 du site, #929). Sous
/// « Porteur non renseigné », un accès ne redit pas le tiret servi : sa ligne l'a déjà dit en clair (#937).
struct CarteDePorteur: View {
    let groupe: GroupeDuParc
    let pli: Pliage
    /// Ce qu'on peut faire d'un accès (#943) ; `nil` : il se lit seulement (le squelette).
    var gestes: GestesDUnAcces?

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
                        // À côté du contenu, que la fiche d'une personne partage sans ses gestes.
                        if let gestes { RangeeDUnAcces(acces: acces, gestes: gestes) }
                    }
                }
            }
        }
    }
}

/// Les gestes offerts sur un accès : le corriger, et — à l'administration seule, comme au serveur — le supprimer.
struct GestesDUnAcces {
    let corriger: (AccesDuParc) -> Void
    var supprimer: ((AccesDuParc) -> Void)?
}

private struct RangeeDUnAcces: View {
    let acces: AccesDuParc
    let gestes: GestesDUnAcces
    @Environment(\.palette) private var palette

    var body: some View {
        RangeeDeGestes {
            bouton(TextesSaisieAcces.corrigerCelui, "corriger", palette.primary) { gestes.corriger(acces) }
            if let supprimer = gestes.supprimer {
                bouton(TextesSaisieAcces.supprimer, "supprimer", palette.danger) { supprimer(acces) }
            }
        }
    }

    /// Plusieurs accès sous un même porteur : chaque geste dit le code du sien à VoiceOver (#950).
    private func bouton(_ libelle: String, _ nom: String, _ teinte: Color, _ agir: @escaping () -> Void) -> some View {
        Button(libelle, action: agir)
            .buttonStyle(.bordered)
            .tint(teinte)
            .gesteEnLigne()
            .accessibilityLabel(TextesSaisieAcces.geste(libelle, sur: acces))
            .accessibilityIdentifier("cs.badge.\(acces.id).\(nom)")
    }
}
