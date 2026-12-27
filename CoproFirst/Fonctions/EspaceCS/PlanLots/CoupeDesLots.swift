// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La coupe (`CoupeLots.svelte`) : les bâtiments étage par étage, les sous-sols par circulation, les lots non
/// situés ; une case ouvre la fiche du lot.
struct CoupeDesLots: View {
    let schema: SchemaDeCoupe
    let allumes: Set<Int>
    let installation: Installation
    /// Le lot désigné depuis sa fiche, à amener à l'écran une fois (`montrer` du site).
    @Binding var aMontrer: Int?
    @Environment(\.palette) private var palette
    @Environment(\.defilementDePage) private var defilement
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    var body: some View {
        Text(TextesPlanLots.aideCoupe).font(.footnote).foregroundStyle(palette.textMuted)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(schema.blocs) { bloc in
                Carte {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(bloc.titre).font(.titre(.title3)).foregroundStyle(palette.text)
                            .accessibilityAddTraits(.isHeader)
                        if let aide = bloc.aide {
                            Text(aide).font(.footnote).foregroundStyle(palette.textMuted)
                        }
                        photos(bloc.photos, de: bloc.titre)
                        ForEach(Array(bloc.rangees.enumerated()), id: \.offset) { _, rangee in
                            rangeeDe(rangee)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .task(id: aMontrer) {
            guard let lot = aMontrer else { return }
            // Le temps que la coupe se pose : avant, la case n'a pas encore de place où défiler.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            withAnimation(mouvementReduit ? nil : .snappy) {
                defilement?.scrollTo(AncreDeLot(id: lot), anchor: .center)
            }
            aMontrer = nil
        }
    }

    /// Dépliées à la demande, comme le bouton du site : la coupe ne lit aucune photo d'elle-même.
    @ViewBuilder private func photos(_ chemins: [String], de lieu: String) -> some View {
        if !chemins.isEmpty {
            DisclosureGroup {
                PiecesJointesView(pieces: PiecesJointes(urls: chemins), installation: installation, format: .compact)
                    .padding(.top, 6)
            } label: {
                Text(TextesPlanLots.photosDe(lieu)).font(.footnote).frame(minHeight: Mise.cible)
            }
            .tint(palette.primary)
        }
    }

    private func rangeeDe(_ rangee: RangeeDeLots) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !rangee.intitule.isEmpty {
                Text(rangee.intitule).styleLibelle().foregroundStyle(palette.textMuted)
            }
            FlowCapsules {
                ForEach(rangee.lots) { lot in caseDe(lot).id(AncreDeLot(id: lot.id)) }
            }
            ForEach(rangee.lots.filter { !$0.photos.isEmpty }) { lot in
                photos(lot.photos, de: lot.nom)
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
