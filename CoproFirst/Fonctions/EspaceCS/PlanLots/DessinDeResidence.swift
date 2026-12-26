// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le contour des bâtiments dans leurs parcelles (`PlanResidenceLecture.svelte`), à l'échelle.
struct DessinDeResidence: View {
    let plan: PlanDeResidence
    @State private var place = CGSize.zero
    @Environment(\.palette) private var palette

    private var cadre: CGRect { CGRect(x: 0, y: 0, width: plan.largeur, height: plan.hauteur) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 4) {
                Canvas { contexte, taille in tracer(&contexte, RepereDuPlan(vue: cadre, place: taille)) }
                    .aspectRatio(plan.largeur / plan.hauteur, contentMode: .fit)
                    .frame(maxHeight: 480)
                    .onGeometryChange(for: CGSize.self, of: \.size) { place = $0 }
                    .accessibilityElement()
                    .accessibilityLabel(TextesPlanLots.planResidence)
                    .accessibilityValue(TextesPlanLots.contourResidence)
                    .accessibilityIdentifier("planLots.contour")
                EchelleDuPlan(vue: cadre, place: place)
            }
            .padding(12)
            .surface(contour: palette.border)
            if !plan.source.isEmpty {
                Text(plan.source).font(.caption).foregroundStyle(palette.textMuted)
            }
        }
    }

    private func tracer(_ contexte: inout GraphicsContext, _ repere: RepereDuPlan) {
        for parcelle in plan.parcelles {
            contexte.stroke(
                repere.trace(parcelle), with: .color(palette.textMuted),
                style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
        for batiment in plan.batiments {
            let forme = repere.trace(batiment.points)
            contexte.fill(forme, with: .color(palette.primaryLight))
            contexte.stroke(forme, with: .color(palette.primary), lineWidth: 1.5)
        }
        for batiment in plan.batiments {
            guard let libelle = batiment.libelle else { continue }
            contexte.draw(
                Text(libelle).font(.caption.weight(.semibold)).foregroundStyle(palette.text),
                at: repere.ecran(batiment.centre))
        }
    }
}
