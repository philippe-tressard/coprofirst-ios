// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le menu Communauté (#582) : tout ce que le compte voit de la Communauté, en trois colonnes —
/// les sondages ouverts, les idées à soutenir, les petites annonces en cours —, chacune dans
/// l'ordre de `CompositionDuCompte` (la tête de chaque colonne est à la une de l'Accueil). Chaque
/// tuile est celle de l'Accueil ; un clic l'ouvre en plein écran. Une colonne vide n'est pas posée.
struct MenuCommunauteView: View {
    let diffusion: DiffusionDuFil
    let navigation: NavigationTV
    @FocusState private var focus: String?
    @Environment(\.palette) private var palette

    var body: some View {
        let communaute = diffusion.fil.communaute
        PageDuHall(residence: diffusion.residence.nom, identifiant: "hall.menu.communaute") {
            if communaute.estVide {
                ContentUnavailableView(EcranDeHall.communauteVide, systemImage: "person.3")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: MiseTV.joint) {
                    colonne(
                        "sondage_ouvert", titre: EcranDeHall.sondages,
                        compte: EcranDeHall.sondagesOuverts(communaute.sondages.count),
                        tuiles: communaute.sondages.map(TuileDuHall.sondage))
                    colonne(
                        "idee", titre: EcranDeHall.idees, compte: EcranDeHall.enCours(communaute.idees.count),
                        tuiles: communaute.idees.map(TuileDuHall.idee))
                    colonne(
                        "annonce", titre: EcranDeHall.petitesAnnonces,
                        compte: EcranDeHall.enCours(communaute.annonces.count),
                        tuiles: communaute.annonces.map(TuileDuHall.annonce))
                }
            }
        }
        .focusEstUnGeste(focus, navigation)
    }

    @ViewBuilder
    private func colonne(_ type: String, titre: String, compte: String, tuiles: [TuileDuHall]) -> some View {
        if !tuiles.isEmpty {
            let nature = NaturesDuFil.parType[type] ?? .inconnue
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(titre).foregroundStyle(palette[keyPath: nature.couleur])
                    Spacer(minLength: MiseTV.joint)
                    Text(compte).foregroundStyle(palette.textMuted).monospacedDigit()
                }
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                ScrollView {
                    LazyVStack(spacing: MiseTV.joint) {
                        ForEach(tuiles) { tuile in
                            BoutonDeTuile(
                                tuile: tuile, diffusion: diffusion, focus: $focus, prefixe: "hall.menu.communaute"
                            ) {
                                navigation.ouvrir(tuile)
                            }
                            .frame(height: MiseTV.tuileDeCommunaute)
                        }
                    }
                    // La place du soulèvement de la tuile qui a le focus.
                    .padding(.vertical, MiseTV.joint)
                }
                .scrollClipDisabled()
            }
            .frame(maxWidth: .infinity)
            // Une colonne est une section du focus : un glissé de côté passe à la colonne voisine.
            .focusSection()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("hall.menu.communaute.\(type)")
        }
    }
}
