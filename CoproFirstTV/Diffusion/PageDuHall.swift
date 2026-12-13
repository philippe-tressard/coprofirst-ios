// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une page de la barre des menus (#582) — l'Accueil, Alertes, Fil, Communauté : l'en-tête posé
/// À LA HAUTEUR de la barre de tvOS, de part et d'autre, puis le contenu, sur le fond de la
/// résidence. Écrite une fois : chaque menu garde ainsi la hauteur qu'avait la grille sans barre.
struct PageDuHall<Contenu: View>: View {
    let residence: String
    /// L'identifiant de la page, pour les tests (`hall.fil`, `hall.menu.alertes`…).
    let identifiant: String
    @ViewBuilder let contenu: Contenu
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: MiseTV.joint) {
            EnTeteDuHall(residence: residence)
            contenu
        }
        .padding(.top, MiseTV.hautDeLEnTete)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Sous la barre des menus, la grille perdait 140 points : l'en-tête la rejoint en haut.
        .ignoresSafeArea(edges: .top)
        .background(palette.bg.ignoresSafeArea())
        // Un conteneur : posé seul, l'identifiant écraserait celui de chaque tuile.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifiant)
    }
}

extension View {
    /// Un focus qui change est un geste (#582) : l'attente de l'inactivité repart. Posé par CHAQUE
    /// page de la barre — sans lui, deux minutes à parcourir un menu ramenaient à l'Accueil.
    func focusEstUnGeste<Valeur: Hashable>(_ focus: Valeur?, _ navigation: NavigationTV) -> some View {
        onChange(of: focus) { navigation.geste() }
        #if DEBUG
            // Le compte des gestes, lu par les tests : un geste se prouve sans horloge (`MenusUITests`).
            .accessibilityValue(String(navigation.gestes))
        #endif
    }
}

/// Le nom de la résidence, puis la date et l'heure de l'Apple TV, relues chaque minute.
struct EnTeteDuHall: View {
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
