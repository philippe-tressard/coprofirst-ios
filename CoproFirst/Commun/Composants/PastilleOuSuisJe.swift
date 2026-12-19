// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// En haut à droite de chaque écran après l'accueil : « où suis-je » — le logo et le
/// nom de la résidence (CoproFirst avant toute résidence), un toucher pour en
/// changer ; la cloche à côté. Aux tailles d'accessibilité, le logo seul : le nom,
/// tronqué de toute façon, prenait la place du titre de l'écran (« Ma rési… », #33) ;
/// VoiceOver le dit, et l'appui long le montre en grand, comme les barres du système.
struct PastilleOuSuisJe: ToolbarContent {
    let installation: Installation?
    var cloche = false
    /// La largeur du nom : `largeurSeule` seule dans la barre ; `largeurAvecVoisin` quand un
    /// élément occupe la gauche (le logement du fil, l'action de la page), sans quoi iOS
    /// replierait la pastille ou la cloche dans « … ».
    var largeurNom: CGFloat = PastilleOuSuisJe.largeurSeule
    /// L'action de la page (`ActionDeMenu`) est posée dans la même barre : à gauche, elle réduit
    /// le nom — au carnet du pliable ouvert, la cloche se repliait dans « … » (#694).
    var avecAction = false
    nonisolated static let largeurSeule: CGFloat = 150
    nonisolated static let largeurAvecVoisin: CGFloat = 104
    /// Lue ici, côté écran : dans la barre, UIKit plafonne la taille de texte.
    @Environment(\.dynamicTypeSize) private var taille
    /// Une fiche ouverte à côté d'une liste partage la barre de la page (#222) : la page
    /// y porte déjà la pastille et la cloche, la fiche ne les double pas.
    @Environment(\.dansLaColonneDeFiche) private var dansLaColonne
    @Environment(\.colonneDeFiche) private var colonne

    /// Le nom, à sa largeur : réduit quand l'action de la page occupe la gauche. La colonne ne
    /// se lit QUE pour une page qui a une action : lue partout, la barre du Fil dépendait de
    /// l'ouverture de la colonne, et au carnet sur iPad la fiche demandée au lancement manquait
    /// (`CarnetUITests`, rouge 3 passages sur 3 au poste, vert 4 sur 4 une fois bornée, #695).
    private var largeur: CGFloat {
        guard avecAction else { return largeurNom }
        let aDroite = TitreDeMenu.actionADroite(barreSurLaFiche: colonne?.barreSurLaFiche == true, taille: taille)
        return aDroite ? largeurNom : min(largeurNom, Self.largeurAvecVoisin)
    }

    var body: some ToolbarContent {
        if !dansLaColonne {
            ToolbarItem(placement: .topBarTrailing) {
                Pastille(installation: installation, largeurNom: largeur, logoSeul: taille.isAccessibilitySize)
            }
            if cloche, let installation { ClocheNotifications(installation: installation) }
        }
    }

    private struct Pastille: View {
        let installation: Installation?
        let largeurNom: CGFloat
        let logoSeul: Bool
        @Environment(Parcours.self) private var parcours
        @Environment(\.palette) private var palette

        var body: some View {
            let nom = installation?.nom ?? ContenuVitrine.nom
            Button {
                parcours.changerDeResidence = true
            } label: {
                HStack(spacing: 6) {
                    LogoResidence(installation: installation).frame(width: 22, height: 22)
                    if !logoSeul {
                        Text(nom)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .frame(maxWidth: largeurNom, alignment: .leading)
                    }
                }
                .foregroundStyle(palette.text)
            }
            .accessibilityLabel(Text("Résidence : \(nom)"))
            .accessibilityShowsLargeContentViewer { Text(nom) }
            .accessibilityHint("Changer de résidence")
            .accessibilityIdentifier("pastille.residence")
        }
    }
}
