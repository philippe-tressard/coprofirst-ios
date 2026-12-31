// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le reste du Fil, en bas de l'écran (#429) : « Et aussi », puis quatre cartes qui avancent
/// d'une place par cran — la première sort à gauche, une carte entre à droite. Jamais en
/// continu ; avec le mouvement réduit, la rangée change en fondu.
///
/// À la télécommande (#582), chaque carte s'ouvre d'un clic ; un glissé au bord fait avancer la
/// rangée d'une carte dans son sens, et elle ne défile plus seule tant que le focus y est.
struct CarrouselDuFil: View {
    let diffusion: DiffusionDuFil
    let reduit: Bool
    let focus: FocusState<String?>.Binding
    let ouvrir: (TuileDuHall) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(EcranDeHall.etAussi)
                Spacer(minLength: MiseTV.joint)
                if diffusion.grille.defile(places: MiseTV.placesCarrousel) {
                    Text(EcranDeHall.position(diffusion.premiere, sur: diffusion.grille.reste.count))
                        .monospacedDigit()
                        .accessibilityIdentifier("hall.carrousel.position")
                }
            }
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .tracking(Mise.approcheLibelle * 2)
            .foregroundStyle(palette.textMuted)
            Group {
                if reduit {
                    rangee.id(diffusion.premiere).transition(.opacity)
                } else {
                    rangee
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: MiseTV.carrousel)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.carrousel")
    }

    private var rangee: some View {
        let cartes = diffusion.carrousel
        return HStack(spacing: MiseTV.joint) {
            ForEach(cartes) { element in
                let tuile = TuileDuHall.carte(element)
                BoutonDeTuile(tuile: tuile, diffusion: diffusion, focus: focus) { ouvrir(tuile) }
                    .frame(width: largeurCarte)
                    .transition(
                        reduit
                            ? .opacity
                            : .asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)))
            }
        }
        // Au bord, le glissé fait entrer la carte suivante (ou la précédente) : le focus garde sa
        // carte, qui glisse d'une place, et la nouvelle paraît sous le pouce.
        .onMoveCommand { sens in
            guard let focalisee = focus.wrappedValue else { return }
            if sens == .right, focalisee == cartes.last.map({ TuileDuHall.carte($0).id }) {
                diffusion.avancer(1)
            } else if sens == .left, focalisee == cartes.first.map({ TuileDuHall.carte($0).id }) {
                diffusion.avancer(-1)
            }
        }
    }

    /// Quatre cartes et trois joints sur la largeur utile de l'écran (1 760 points).
    private var largeurCarte: CGFloat {
        let places = CGFloat(MiseTV.placesCarrousel)
        return (MiseTV.largeurUtile - MiseTV.joint * (places - 1)) / places
    }
}

/// Une tuile qui s'ouvre d'un clic (#582) : la carte de tvOS, qui se soulève sous le focus
/// (`.card` : agrandie, ombrée, comme les affiches de l'app TV) — le style du système, jamais
/// un agrandissement recopié.
struct BoutonDeTuile: View {
    let tuile: TuileDuHall
    let diffusion: DiffusionDuFil
    let focus: FocusState<String?>.Binding
    /// Le début de son identifiant : une même carte est à l'Accueil et dans le menu Fil.
    var prefixe = "hall.tuile"
    let ouvrir: () -> Void

    var body: some View {
        Button(action: ouvrir) {
            TuileView(tuile: tuile, diffusion: diffusion)
        }
        .buttonStyle(.card)
        .focused(focus, equals: tuile.id)
        .accessibilityIdentifier("\(prefixe).\(tuile.id)")
    }
}

extension ElementDuHall {
    /// Sa ligne d'informations : ce qui la commence (le délai, la date), le lieu, les photos à
    /// lire à l'ouverture — « J-2 · Parking · 3 photos » ; rien quand tout manque.
    func ligne(debut: String?) -> String? {
        let morceaux = [debut, lieu, photos.isEmpty ? nil : EcranDeHall.photos(photos.count)].compactMap { $0 }
        return morceaux.isEmpty ? nil : morceaux.joined(separator: Separateur.point)
    }
}

/// Une carte du reste du Fil (#582) : sa rubrique, son délai ou sa date et son lieu, son titre et
/// deux lignes de texte. Son QR code et ses photos attendent la lecture : un clic l'ouvre.
struct CarteDuHallView: View {
    let element: ElementDuHall
    @Environment(\.palette) private var palette

    var body: some View {
        let nature = element.nature
        VStack(alignment: .leading, spacing: 8) {
            EnTeteDeTuile(libelle: nature.libelle, icone: nature.icone)
                .foregroundStyle(palette[keyPath: nature.couleur])
            Text(meta)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.textMuted)
                .lineLimit(1)
            TitreEtTexte(
                titre: element.titre, detail: element.detail, evenement: element.evenement,
                police: .callout.weight(.semibold)
            )
            .foregroundStyle(palette.text)
        }
        .surfaceDeTuile(palette.surface)
        .overlay(RoundedRectangle(cornerRadius: MiseTV.rayon, style: .continuous).stroke(palette.border))
    }

    /// « J-2 · Parking · 3 photos » : le délai servi ou la date, le lieu, les photos à lire.
    private var meta: String {
        element.ligne(debut: element.echeance ?? FormatsDuSite.jourCourt(element.date)) ?? ""
    }
}
