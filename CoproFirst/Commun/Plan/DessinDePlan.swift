// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le dessin d'un étage : pincer l'agrandit, le doigt ne le déplace qu'agrandi — sinon il fait défiler la page.
/// Le dessin est muet pour VoiceOver : chaque pièce d'un lot nommé y est un élément à part.
struct DessinDePlan: View {
    let etage: EtagePlan
    let allumes: Set<Int>
    @Binding var vue: CGRect
    /// La place du dessin, dite à qui ouvre le plan de plus près.
    var mesure: (CGSize) -> Void = { _ in }
    var toucher: (ZoneDuPlan?) -> Void = { _ in }
    @State private var departDuZoom: CGRect?
    @State private var departDuDeplacement: CGRect?
    /// Retombent seuls à la fin d'un geste, annulé compris — `onEnded` ne vient pas d'un geste annulé.
    @GestureState private var pince = false
    @GestureState private var glisse = false
    @State private var appel = false
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduit

    private var allumees: [ZoneDuPlan] {
        etage.zones.filter { zone in zone.lots.contains { allumes.contains($0.id) } }
    }

    private var agrandi: Bool { GeometriePlan.zoom(vue, dans: etage.cadre) > 1.01 }

    var body: some View {
        GeometryReader { lecture in
            let repere = RepereDuPlan(vue: vue, place: lecture.size)
            let trace = TraceDuPlan(etage: etage, allumees: allumees, repere: repere, palette: palette)
            ZStack {
                Canvas { contexte, _ in trace.fonds(&contexte) }
                    .accessibilityHidden(true)
                aplat(repere)
                Canvas { contexte, _ in trace.dessus(&contexte) }
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture { point in toucher(zone(en: repere.metres(point))) }
            .gesture(pincer(repere))
            .gesture(glisser(repere), including: agrandi ? .all : .subviews)
            .onChange(of: pince) { _, enCours in if !enCours { departDuZoom = nil } }
            .onChange(of: glisse) { _, enCours in if !enCours { departDuDeplacement = nil } }
            // HORS de la surface qui porte les gestes : seule pièce nommée, elle y était absorbée, et prenait
            // son nom avec le cadre de tout le dessin.
            .overlay(alignment: .topLeading) { pieces(repere) }
            .overlay(alignment: .topLeading) { entrees(repere) }
            .onAppear { mesure(lecture.size) }
            .onChange(of: lecture.size) { _, place in mesure(place) }
        }
        .aspectRatio(etage.cadre.width / etage.cadre.height, contentMode: .fit)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(TextesPlan.plan(etage.batiment, etage.libelle))
        .accessibilityIdentifier("plan.dessin.\(etage.id)")
        .quandVisible { appel = true }
    }

    /// L'aplat du lot en valeur, qui bat trois fois à l'arrivée puis reste — jamais sous mouvement réduit.
    private func aplat(_ repere: RepereDuPlan) -> some View {
        Path { chemin in
            for zone in allumees { chemin.addPath(repere.trace(zone.points)) }
        }
        .fill(palette.accentPlein)
        .phaseAnimator([1.0, 0, 1, 0, 1, 0], trigger: appel) { forme, opacite in
            forme.opacity(reduit ? 1 : opacite)
        } animation: { _ in
            .easeInOut(duration: 0.45)
        }
        .accessibilityHidden(true)
    }

    /// Une pièce par lot nommé, à sa place : le dessin est muet pour VoiceOver.
    private func pieces(_ repere: RepereDuPlan) -> some View {
        ForEach(etage.zones.filter { !$0.lots.isEmpty }) { zone in
            let boite = repere.cadre(zone.points).intersection(CGRect(origin: .zero, size: repere.place))
            if !boite.isNull {
                Color.clear
                    .frame(width: boite.width, height: boite.height)
                    .accessibilityElement()
                    .accessibilityLabel(zone.lots.map(\.nom).joined(separator: ", "))
                    .accessibilityAddTraits(allumees.contains { $0.id == zone.id } ? .isSelected : [])
                    .accessibilityAction { toucher(zone) }
                    .accessibilityIdentifier("plan.zone.\(zone.id)")
                    .offset(x: boite.minX, y: boite.minY)
                    .allowsHitTesting(false)
            }
        }
    }

    private func entrees(_ repere: RepereDuPlan) -> some View {
        ForEach(Array(etage.entrees.enumerated()), id: \.offset) { rang, entree in
            let point = repere.ecran(entree.depuis)
            Color.clear
                .frame(width: 24, height: 24)
                .accessibilityElement()
                .accessibilityLabel(entree.libelle)
                .accessibilityIdentifier("plan.entree.\(rang)")
                .offset(x: point.x - 12, y: point.y - 12)
                .allowsHitTesting(false)
        }
    }

    private func zone(en point: CGPoint) -> ZoneDuPlan? {
        etage.zones.last { zone in
            !zone.lots.isEmpty
                && Path { chemin in
                    chemin.addLines(zone.points)
                    chemin.closeSubpath()
                }.contains(point)
        }
    }

    private func pincer(_ repere: RepereDuPlan) -> some Gesture {
        MagnifyGesture()
            .updating($pince) { _, etat, _ in etat = true }
            .onChanged { geste in
                let depart = departDuZoom ?? vue
                departDuZoom = depart
                let autour = RepereDuPlan(vue: depart, place: repere.place).metres(geste.startLocation)
                vue = GeometriePlan.zoomer(depart, de: geste.magnification, autour: autour, dans: etage.cadre)
            }
    }

    private func glisser(_ repere: RepereDuPlan) -> some Gesture {
        DragGesture()
            .updating($glisse) { _, etat, _ in etat = true }
            .onChanged { geste in
                let depart = departDuDeplacement ?? vue
                departDuDeplacement = depart
                let echelle = RepereDuPlan(vue: depart, place: repere.place).pointsParMetre
                let ecart = CGSize(
                    width: -geste.translation.width / echelle, height: -geste.translation.height / echelle)
                vue = GeometriePlan.deplacer(depart, de: ecart, dans: etage.cadre)
            }
    }
}

extension View {
    /// Quand la vue arrive sous les yeux : un plan sous un lot est hors de l'écran à son apparition. Avant
    /// iOS 18, à l'apparition.
    @ViewBuilder fileprivate func quandVisible(_ geste: @escaping () -> Void) -> some View {
        if #available(iOS 18, *) {
            onScrollVisibilityChange(threshold: 0.5) { visible in if visible { geste() } }
        } else {
            onAppear(perform: geste)
        }
    }
}
