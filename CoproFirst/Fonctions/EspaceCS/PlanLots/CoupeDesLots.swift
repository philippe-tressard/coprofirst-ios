// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La coupe (`CoupeLots.svelte`) : les bâtiments étage par étage, les sous-sols par circulation, les lots non
/// situés ; une case ouvre la fiche du lot.
struct CoupeDesLots: View {
    let schema: SchemaDeCoupe
    let allumes: Set<Int>
    @Environment(\.palette) private var palette

    var body: some View {
        Text(TextesPlanLots.aideCoupe).font(.footnote).foregroundStyle(palette.textMuted)
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(schema.blocs) { bloc in
                Carte {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(bloc.titre).font(.titre(.title3)).foregroundStyle(palette.text)
                            .accessibilityAddTraits(.isHeader)
                        if let aide = bloc.aide {
                            Text(aide).font(.footnote).foregroundStyle(palette.textMuted)
                        }
                        ForEach(Array(bloc.rangees.enumerated()), id: \.offset) { _, rangee in
                            rangeeDe(rangee)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func rangeeDe(_ rangee: RangeeDeLots) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !rangee.intitule.isEmpty {
                Text(rangee.intitule).styleLibelle().foregroundStyle(palette.textMuted)
            }
            FlowCapsules {
                ForEach(rangee.lots) { lot in caseDe(lot) }
            }
        }
    }

    private func caseDe(_ lot: CaseDeLot) -> some View {
        let allume = allumes.contains(lot.id)
        let lu = lot.nomCourant != nil && lot.numeroUsage != nil
            ? TextesPlanLots.nomEtPorte(lot.nom, lot.repere) : lot.nom
        return LienDeFiche(valeur: FicheAOuvrir.lot(lot.id)) {
            VStack(spacing: 2) {
                Text(lot.repere).font(.headline).foregroundStyle(palette.text)
                Text(lot.numeroUsage == nil ? lot.libelleNature : TextesPlanLots.lot(lot.numero))
                    .font(.caption)
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minWidth: Mise.cible, minHeight: Mise.cible)
            .surface(
                contour: allume ? palette.accent : palette.border, epaisseur: allume ? 3 : 1,
                rayon: Mise.rayonTuile)
        }
        .buttonStyle(StyleCarte())
        .rangeeChoisie(FicheAOuvrir.lot(lot.id))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lu)
        .accessibilityAddTraits(allume ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("planLots.case.\(lot.id)")
    }
}
