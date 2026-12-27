// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La navigation de l'iPhone pliable ouvert (#119) : le carnet de la résidence. La page
/// retenue occupe la double page ; les intercalaires, sur la tranche droite, remplacent la
/// barre du bas — toutes les pages dans l'ordre réglé par l'administration (`pages_order`),
/// puis Profil et À propos. Une page que l'app ne porte pas encore s'ouvre sur « Bientôt »,
/// comme dans les autres présentations. Plié, l'app garde la barre du bas.
///
/// Où iOS range l'heure dans une bande à droite, la tranche s'y pose, sous l'heure (#852) :
/// une colonne, pas deux.
struct Carnet: View {
    let pages: [PageDeNavigation]
    let installation: Installation
    @State private var ecran = EcranMasque()

    var body: some View {
        GeometryReader { cadre in
            let bande = BandeDeLHeure(marges: cadre.safeAreaInsets, ecran: ecran)
            HStack(spacing: 0) {
                PageRetenue(pages: pages, installation: installation)
                    .frame(maxWidth: .infinity)
                // Plafonnée AU-DESSUS des intercalaires : leur largeur (`@ScaledMetric`) lit la
                // taille de leur environnement, et s'étirait au tiers de l'écran au plus grand texte.
                Intercalaires(pages: pages, bande: bande)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .ignoresSafeArea(.container, edges: bande == nil ? [] : .trailing)
        }
        .lectureDesZonesMasquees($ecran)
    }
}

/// Les intercalaires sur la tranche : celui de la page ouverte prend le fond de la page,
/// comme l'onglet d'un classeur qui dépasse de sa feuille ; les autres restent sur la
/// tranche. La colonne défile quand les pages dépassent sa hauteur (grand texte). Un libellé
/// ne se coupe jamais au milieu d'un mot (#33) : il descend d'une taille, au besoin sous la
/// taille par défaut, plutôt que d'écrire « Communau-té ». Ouvrir un intercalaire ne change
/// que sa couleur et son fond, jamais sa graisse : rien ne bouge sous le doigt.
struct Intercalaires: View {
    /// Le retrait du libellé de part et d'autre, dans la tranche.
    static let retrait: CGFloat = 4

    let pages: [PageDeNavigation]
    /// La bande de l'heure où se pose la tranche ; `nil` : à côté de la page, sur sa hauteur.
    let bande: BandeDeLHeure?
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @Environment(\.displayScale) private var echelle
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    /// La tranche s'élargit avec le texte, jusqu'à la taille où les libellés se plafonnent.
    @ScaledMetric(relativeTo: .caption2) private var largeur = Mise.tranche

    /// La place que prennent les intercalaires.
    private struct Serrage: Hashable {
        var ecart: CGFloat = 8
        /// De part et d'autre du filet qui précède Profil et À propos ; `nil` : l'écart du système.
        var filet: CGFloat?
        /// L'image réduite, contre son libellé : la place que prennent des libellés de deux lignes.
        var petiteImage = false
        /// Même au plus serré, tout ne tient pas : la colonne défile.
        var defile = false
    }

    /// Sous l'heure, une centaine de points manquent : les écarts se resserrent, jamais la cible
    /// du doigt (#852, décision du 27/12/2026). Au plus serré, la colonne défile : à 44 points, les
    /// treize entrées d'un administrateur membre du conseil ne tiennent pas.
    private static let serragesSousLHeure = [
        Serrage(), Serrage(ecart: 4, filet: 8), Serrage(ecart: 2, filet: 4), Serrage(ecart: 0, filet: 2),
        Serrage(ecart: 0, filet: 0), Serrage(ecart: 0, filet: 0, petiteImage: true),
        Serrage(ecart: 0, filet: 2, defile: true),
    ]
    /// Le serrage retenu sous l'heure, que mesure `choixDuSerrage`.
    @State private var serrageRetenu = Serrage()

    /// Ce qui peut faire sortir l'intercalaire ouvert de la partie visible.
    private struct Visee: Equatable {
        let onglet: String
        let serrage: Serrage
        let bande: BandeDeLHeure?
    }

    var body: some View {
        let serrage = bande == nil ? Serrage() : serrageRetenu
        ScrollViewReader { defilement in
            ScrollView(.vertical) { colonne(serrage) }
                .onChange(of: Visee(onglet: parcours.onglet, serrage: serrage, bande: bande), initial: true) {
                    defilement.scrollTo($1.onglet)
                }
        }
        .scrollIndicators(serrage.defile ? .automatic : .hidden)
        .scrollIndicatorsFlash(trigger: serrage.defile)
        .overlay(alignment: .top) { if serrage.defile { finDeLaTranche } }
        // Sous l'heure, sans jamais défiler derrière elle.
        .padding(.top, bande?.sousLHeure ?? 0)
        // Plus large que la bande au grand texte, la tranche déborde sur la page, pas à côté.
        .frame(width: max(largeur, bande.map { $0.largeur + BandeDeLHeure.filet } ?? 0))
        .background { choixDuSerrage }
        .background(palette.surface)
        // Le filet qui sépare la tranche de la page ; l'intercalaire ouvert le recouvre.
        .background(alignment: .leading) {
            Rectangle().fill(palette.border).frame(width: 1 / echelle).ignoresSafeArea()
        }
        .sensoryFeedback(.selection, trigger: parcours.onglet)
    }

    /// Le serrage le plus ample où toutes les entrées tiennent sous l'heure, sinon le défilement ;
    /// jugé sur la hauteur de l'ÉCRAN : sur celle qui reste, le clavier déplaçait les intercalaires
    /// à chaque saisie, même en l'ignorant (`ignoresSafeArea(.keyboard)` rendait le bas en plus).
    @ViewBuilder private var choixDuSerrage: some View {
        if let bande {
            ViewThatFits(in: .vertical) {
                ForEach(Self.serragesSousLHeure, id: \.self) { essai in
                    colonne(essai).onAppear { serrageRetenu = essai }
                }
            }
            .frame(height: bande.hauteur, alignment: .top)
            .hidden()
        }
    }

    /// Quand la colonne défile, elle s'efface au-dessus du coin arrondi de l'écran, qui couperait
    /// l'entrée du bas : à treize, la douzième est entière, et rien ne se voit de la dernière.
    @ViewBuilder private var finDeLaTranche: some View {
        if let bande {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                LinearGradient(
                    colors: [palette.surface.opacity(0), palette.surface], startPoint: .top, endPoint: .bottom)
                    .frame(height: 6)
                palette.surface.frame(height: BandeDeLHeure.coin)
            }
            .frame(height: bande.hauteur + BandeDeLHeure.coin)
            .padding(.leading, 1 / echelle)
            .allowsHitTesting(false)
        }
    }

    private func colonne(_ serrage: Serrage) -> some View {
        // Au plus serré, rien en trop : les douze entrées d'un membre du conseil s'arrêtent
        // au-dessus du coin arrondi de l'écran, qui rognait « À propos » (vu le 27/12/2026).
        VStack(spacing: 0) {
            ForEach(pages) { page in
                intercalaire(
                    page.id, libelle: page.libelle, symbole: Pictogrammes.symbole(page.icone), serrage: serrage)
            }
            Divider().padding(.vertical, serrage.filet)
            ForEach(EntreeFixe.allCases) { fixe in
                intercalaire(fixe.rawValue, libelle: fixe.libelle, symbole: fixe.symbole, serrage: serrage)
            }
        }
        .padding(.vertical, serrage == Serrage() ? nil : serrage.ecart * 2)
    }

    private func intercalaire(_ id: String, libelle: String, symbole: String, serrage: Serrage) -> some View {
        let ouvert = parcours.onglet == id
        return Button {
            withAnimation(mouvementReduit ? nil : .snappy) { parcours.onglet = id }
        } label: {
            VStack(spacing: serrage.petiteImage ? 2 : 4) {
                Image(systemName: symbole).font(.body).imageScale(serrage.petiteImage ? .small : .medium)
                TexteSansCoupure(texte: libelle, style: .caption2, alignement: .center, plancher: .xSmall)
            }
            .foregroundStyle(ouvert ? palette.primary : palette.textMuted)
            .frame(maxWidth: .infinity, minHeight: Mise.cible)
            .padding(.vertical, serrage.ecart)
            .padding(.horizontal, Self.retrait)
            .background {
                if ouvert {
                    UnevenRoundedRectangle(topLeadingRadius: Mise.rayon, bottomLeadingRadius: Mise.rayon)
                        .fill(palette.bg)
                        .padding(.leading, -1 / echelle)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .id(id)
        .accessibilityLabel(libelle)
        .accessibilityIdentifier("carnet.\(id)")
        .accessibilityAddTraits(ouvert ? .isSelected : [])
    }
}
