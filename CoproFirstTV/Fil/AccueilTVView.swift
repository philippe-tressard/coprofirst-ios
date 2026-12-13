// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'Accueil de la TV du compte (#429, maquette 5.2 ; #443), sur fond clair : le nom et l'heure de
/// l'Apple TV en tête ; en haut, les alertes non lues, l'urgence et les épinglés ; au milieu, la
/// communauté ; en bas, le reste du Fil qui avance par crans. Chaque tuile se soulève sous le
/// focus et s'ouvre d'un clic (#582).
struct AccueilTVView: View {
    let diffusion: DiffusionDuFil
    let navigation: NavigationTV
    let reduit: Bool
    @FocusState private var focus: String?
    /// Le focus a-t-il été posé sur la première tuile ? Une fois : au retour de Réglages, tvOS le
    /// rend où il était.
    @State private var focusPose = false
    @Environment(\.palette) private var palette

    var body: some View {
        let grille = diffusion.grille
        VStack(alignment: .leading, spacing: MiseTV.joint) {
            EnTeteDuHall(residence: diffusion.residence.nom)
            if !diffusion.lue {
                ProgressView(EcranDeHall.lectureDuFil).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if diffusion.fil.estVide {
                ContentUnavailableView(
                    EcranDeHall.filVide, systemImage: "newspaper", description: Text(EcranDeHall.filVideMessage)
                )
                .accessibilityIdentifier("hall.filVide")
            } else {
                rangee(grille.haut)
                rangee(grille.milieu)
                if !grille.reste.isEmpty {
                    CarrouselDuFil(diffusion: diffusion, reduit: reduit, focus: $focus, ouvrir: navigation.ouvrir)
                }
            }
        }
        .padding(.top, MiseTV.hautDeLEnTete)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Sous la barre des menus, la grille perdait 140 points : l'en-tête la rejoint en haut.
        .ignoresSafeArea(edges: .top)
        .background(palette.bg.ignoresSafeArea())
        .animation(reduit ? .easeInOut(duration: RythmeTV.fondu) : .smooth(duration: 0.9), value: diffusion.premiere)
        .animation(.smooth(duration: RythmeTV.fondu), value: diffusion.fil)
        // Le focus part de la première tuile, pas de la barre des menus : la grille se lit d'abord.
        .task(id: diffusion.lue) {
            guard diffusion.lue, !focusPose else { return }
            focusPose = true
            focus = premiere
        }
        // Revenu par l'inactivité, le focus quitte le carrousel : il y repart seul.
        .onChange(of: navigation.retours) { focus = premiere }
        .onChange(of: focus) { _, focus in
            navigation.focusDansLeCarrousel = focus?.hasPrefix(TuileDuHall.prefixeCarte) ?? false
            navigation.geste()
        }
        // Un conteneur : posé seul, l'identifiant écraserait celui de chaque tuile.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.fil")
    }

    /// La première tuile de la grille, où le focus se pose.
    private var premiere: String? {
        (diffusion.grille.haut.first ?? diffusion.grille.milieu.first)?.id
    }

    @ViewBuilder
    private func rangee(_ tuiles: [TuileDuHall]) -> some View {
        if !tuiles.isEmpty {
            RangeeParPoids(ecart: MiseTV.joint) {
                ForEach(tuiles) { tuile in
                    BoutonDeTuile(tuile: tuile, diffusion: diffusion, focus: $focus) { navigation.ouvrir(tuile) }
                        .layoutValue(key: PoidsDansLaRangee.self, value: tuile.poids)
                }
            }
            .frame(maxHeight: .infinity)
            // Une rangée est une section du focus : un glissé vers le bas va à la rangée du dessous,
            // même si aucune tuile n'est juste sous le pouce.
            .focusSection()
        }
    }
}

/// Le nom de la résidence, puis la date et l'heure de l'Apple TV, relues chaque minute.
private struct EnTeteDuHall: View {
    let residence: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(residence)
                .font(.titre(.title3))
                .foregroundStyle(palette.text)
                .lineLimit(1)
                .frame(maxWidth: MiseTV.largeurDuNom, alignment: .leading)
                .accessibilityIdentifier("hall.residence")
            Spacer(minLength: MiseTV.joint)
            TimelineView(.everyMinute) { contexte in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(FormatsDuSite.jourCourt(contexte.date)).font(.headline)
                    Text(FormatsDuSite.heure(contexte.date)).font(.title3.weight(.semibold).monospacedDigit())
                }
                .foregroundStyle(palette.textMuted)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hall.heure")
            }
        }
    }
}
