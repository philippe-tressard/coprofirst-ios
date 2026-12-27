// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un lot demandé au plan. Chaque demande diffère de la précédente, même pour le même lot : il se recadre ;
/// un retour de fiche, lui, ne demande rien.
struct LotVise: Hashable, Sendable {
    let lot: Int
    private let rang: Int

    init(_ lot: Int, apres precedente: LotVise?) {
        self.lot = lot
        rang = (precedente?.rang ?? 0) + 1
    }
}

/// Un étage et ce qu'il situe (`NiveauSitue.svelte`) : le titre, le bâtiment et l'étage avant le dessin, les
/// gestes, la légende et la source.
struct PlanSitue<Suite: View>: View {
    /// `nil` : le bâtiment et l'étage seuls (l'Espace CS, où les choix au-dessus disent déjà quoi).
    let titre: String?
    let etage: EtagePlan
    let allumes: Set<Int>
    /// « Mes lots » : le plan s'ouvre assez près pour que mon numéro s'y lise (#3999).
    var approcher = false
    /// L'Espace CS : la forme touchée s'allume (`fiches` de `PlanNiveau.svelte`).
    var marquerLeTouche = false
    /// Le lot demandé : sa forme s'ouvre nommée, et grossie si elle est petite (`ouvrir` de `PlanNiveau.svelte`).
    var vise: LotVise?
    /// Sous le nom du lot touché, d'après ses lots ; aucun tant que rien n'est touché.
    @ViewBuilder let suite: ([LotDeZoneDuPlan]) -> Suite
    @State private var vue: CGRect?
    @State private var place = CGSize.zero
    @State private var touches: [LotDeZoneDuPlan] = []
    /// La demande déjà servie : au retour d'une fiche, le plan reste où on l'a laissé.
    @State private var ouvert: LotVise?
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduit

    private var vueCourante: Binding<CGRect> {
        Binding(get: { vue ?? etage.cadre }, set: { vue = $0 })
    }

    var body: some View {
        let partages = etage.partages(parmi: allumes)
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                if let titre { Text(titre).font(.headline).foregroundStyle(palette.text) }
                Text(etage.batiment + Separateur.point + etage.libelle)
                    .font(.titre(.title3))
                    .foregroundStyle(palette.primary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if !partages.isEmpty {
                Text(TextesPlan.partage(partages.joined(separator: ", ")))
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
            }
            dessin
            if !touches.isEmpty {
                Text(touches.map(\.nom).joined(separator: ", "))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(palette.text)
                    .accessibilityIdentifier("plan.nomme")
            }
            suite(touches)
            boutons
            LegendeDuPlan(etage: etage)
            Text(TextesPlan.source).font(.caption).foregroundStyle(palette.textMuted)
        }
        .onChange(of: vise, initial: true) { _, demande in
            guard let demande, demande != ouvert,
                let zone = etage.zones.first(where: { $0.lots.contains { $0.id == demande.lot } })
            else { return }
            ouvert = demande
            touches = zone.lots
            vue = GeometriePlan.vueSur(zone.points, centre: zone.centre, dans: etage.cadre)
        }
    }

    private var marques: Set<Int> { marquerLeTouche ? allumes.union(touches.map(\.id)) : allumes }

    private var dessin: some View {
        let cotes = etage.orientations
        return VStack(spacing: 4) {
            cote(cotes.haut)
            HStack(spacing: 4) {
                coteDebout(cotes.gauche, -90)
                DessinDePlan(etage: etage, allumes: marques, vue: vueCourante, mesure: mesurer) { zone in
                    touches = zone?.lots ?? []
                }
                .frame(maxHeight: 480)
                coteDebout(cotes.droite, 90)
            }
            cote(cotes.bas)
            EchelleDuPlan(vue: vueCourante.wrappedValue, place: place)
        }
        .padding(12)
        .surface(contour: palette.border)
    }

    @ViewBuilder private func cote(_ nom: String?) -> some View {
        if let nom { Text(nom).font(.caption).foregroundStyle(palette.textMuted) }
    }

    @ViewBuilder private func coteDebout(_ nom: String?, _ angle: Double) -> some View {
        if let nom {
            Text(nom).font(.caption).foregroundStyle(palette.textMuted)
                .fixedSize()
                .rotationEffect(.degrees(angle))
                .frame(width: 16)
        }
    }

    private var boutons: some View {
        let zoom = GeometriePlan.zoom(vueCourante.wrappedValue, dans: etage.cadre)
        return FlowCapsules {
            bouton(TextesPlan.agrandir, "plus.magnifyingglass", "plan.agrandir", zoom < Mise.zoomPlanMax) {
                zoomer(1.6)
            }
            bouton(TextesPlan.reduire, "minus.magnifyingglass", "plan.reduire", zoom > 1.01) { zoomer(1 / 1.6) }
            bouton(TextesPlan.toutVoir, "arrow.up.left.and.arrow.down.right", "plan.tout", zoom > 1.01) {
                animer { vue = etage.cadre }
            }
        }
    }

    private func bouton(
        _ libelle: String, _ symbole: String, _ identifiant: String, _ actif: Bool, _ geste: @escaping () -> Void
    ) -> some View {
        Button(action: geste) { Label(libelle, systemImage: symbole) }
            .buttonStyle(.bordered)
            .elementIdentifie(identifiant, lu: libelle)
            .accessibilityAddTraits(.isButton)
            // Après l'élément unique : posé avant, VoiceOver ne le disait plus grisé.
            .disabled(!actif)
    }

    private func zoomer(_ facteur: CGFloat) {
        let courante = vueCourante.wrappedValue
        let centre = CGPoint(x: courante.midX, y: courante.midY)
        animer { vue = GeometriePlan.zoomer(courante, de: facteur, autour: centre, dans: etage.cadre) }
    }

    private func animer(_ geste: () -> Void) {
        withAnimation(reduit ? nil : .snappy(duration: 0.2), geste)
    }

    /// La portion d'un bâtiment est déjà assez près : elle se montre toute (`approcher` du site).
    private func mesurer(_ nouvelle: CGSize) {
        place = nouvelle
        guard approcher, vue == nil, etage.portions.isEmpty, nouvelle.width > 0,
            let mienne = etage.zones.first(where: { zone in zone.lots.contains { allumes.contains($0.id) } })
        else { return }
        let taille = GeometriePlan.enMetres(.monLot, vue: etage.cadre, place: nouvelle)
        vue = GeometriePlan.vueLisible(etage.cadre, centre: mienne.centre, taille: taille, place: nouvelle)
    }
}

extension PlanSitue where Suite == EmptyView {
    init(titre: String?, etage: EtagePlan, allumes: Set<Int>, approcher: Bool = false) {
        self.init(titre: titre, etage: etage, allumes: allumes, approcher: approcher) { _ in EmptyView() }
    }
}

/// La barre d'échelle sous un dessin, une fois sa place mesurée.
struct EchelleDuPlan: View {
    let vue: CGRect
    let place: CGSize
    @Environment(\.palette) private var palette

    var body: some View {
        if place.width > 0 {
            let repere = RepereDuPlan(vue: vue, place: place)
            let metres = GeometriePlan.barreDEchelle(largeur: vue.width)
            HStack(spacing: 6) {
                Rectangle().fill(palette.text).frame(width: CGFloat(metres) * repere.pointsParMetre, height: 2)
                Text(verbatim: "\(metres) m").font(.caption2).foregroundStyle(palette.textMuted)
                Spacer(minLength: 0)
            }
        }
    }
}

/// Les teintes puis les signes d'un étage, nommés par le serveur — lisibles sans le dessin.
private struct LegendeDuPlan: View {
    let etage: EtagePlan
    @Environment(\.palette) private var palette

    var body: some View {
        FlowCapsules {
            ForEach(etage.legende, id: \.teinte) { entree in
                HStack(spacing: 6) {
                    ZStack {
                        ForEach(Array(TeintesDuPlan.fonds(entree.teinte, palette).enumerated()), id: \.offset) {
                            RoundedRectangle(cornerRadius: Mise.rayonTuile / 4).fill($0.element)
                        }
                        RoundedRectangle(cornerRadius: Mise.rayonTuile / 4)
                            .stroke(TeintesDuPlan.trait(entree.teinte, palette))
                    }
                    .frame(width: 12, height: 12)
                    Text(entree.libelle)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(etage.signesDeLegende, id: \.nature) { signe in
                Label {
                    Text(signe.libelle)
                } icon: {
                    Image(systemName: TeintesDuPlan.symbole(signe.nature))
                        .foregroundStyle(TeintesDuPlan.couleur(signe.nature, palette))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.caption)
        .foregroundStyle(palette.text)
    }
}
