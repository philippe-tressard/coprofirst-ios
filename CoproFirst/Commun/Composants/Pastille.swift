// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une pastille de filtre. Le compte ne s'affiche que sur la pastille retenue.
struct Pastille: View {
    let libelle: String
    let retenue: Bool
    var compte: Int?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(libelle)
                if retenue, let compte {
                    Text(FormatsDuSite.nombre(compte))
                        .monospacedDigit()
                        .fontWeight(.bold)
                }
            }
            .habitDePastille(retenue: retenue)
        }
        .buttonStyle(.plain)
        // Le libellé reste le nom du filtre ; le compte est sa valeur.
        .accessibilityLabel(libelle)
        .accessibilityAddTraits(retenue ? .isSelected : [])
        .accessibilityValue(retenue && compte != nil ? Text("\(compte ?? 0) dossiers") : Text(""))
    }
}

extension View {
    /// L'habit d'une pastille de filtre, retenue ou non : la `Pastille` et le menu d'un filtre le partagent.
    func habitDePastille(retenue: Bool) -> some View { modifier(HabitDePastille(retenue: retenue)) }
}

private struct HabitDePastille: ViewModifier {
    let retenue: Bool
    @Environment(\.palette) private var palette
    /// La hauteur d'une ligne, qui suit la taille du texte : sa moitié borne l'arrondi (#775).
    @ScaledMetric(relativeTo: .subheadline) private var ligne: CGFloat = 22

    func body(content: Content) -> some View {
        let forme = FormeDePastille(borne: max(Mise.cible, ligne) / 2)
        content
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: Mise.cible)
            .foregroundStyle(retenue ? palette.surPlein : palette.text)
            .background(retenue ? palette.primaryPlein : palette.surface, in: forme)
            .overlay {
                if !retenue {
                    forme.strokeBorder(palette.border, lineWidth: 1)
                }
            }
            .contentShape(forme)
    }
}

/// La forme d'une pastille : la capsule tant que le libellé tient sur une ligne ; plus haute, un rectangle à
/// l'arrondi borné, où le texte reste dedans (#775).
struct FormeDePastille: InsettableShape {
    let borne: CGFloat
    var retrait: CGFloat = 0

    static func rayon(hauteur: CGFloat, borne: CGFloat) -> CGFloat { min(hauteur / 2, borne) }

    func path(in cadre: CGRect) -> Path {
        let dedans = cadre.insetBy(dx: retrait, dy: retrait)
        let rayon = Self.rayon(hauteur: cadre.height, borne: borne)
        guard rayon < cadre.height / 2 else { return Capsule().path(in: dedans) }
        return RoundedRectangle(cornerRadius: max(0, rayon - retrait), style: .circular).path(in: dedans)
    }

    func inset(by amount: CGFloat) -> FormeDePastille {
        FormeDePastille(borne: borne, retrait: retrait + amount)
    }
}
