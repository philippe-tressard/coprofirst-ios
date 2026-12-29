// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'invitation à mettre l'app à jour (#890, coprofirst#4301) : la résidence sert la version minimale
/// (`version_minimale_coprofirst-ios` de GET /config, `vX.Y.Z` ou vide). La comparaison se fait sur l'appareil :
/// la version installée ne part nulle part.
enum MiseAJour {
    static let fiche = URL(string: "https://apps.apple.com/app/id6834326392")

    /// Vrai sous la version minimale servie. Vide, absente ou illisible, d'un côté ou de l'autre : rien.
    static func proposee(installee: String?, minimale: String?) -> Bool {
        let texte = minimale?.trimmingCharacters(in: .whitespaces) ?? ""
        guard let installee = VersionContrat(installee),
            let minimale = VersionContrat(texte.hasPrefix("v") ? String(texte.dropFirst()) : texte)
        else { return false }
        return installee < minimale
    }

    static var invitation: String { Langue.texte("Une version plus récente de CoproFirst est disponible.") }
    static var mettreAJour: String { Langue.texte("Mettre à jour") }
    static var fermer: String { Langue.texte("Fermer") }
}

/// Sous la barre de la page, tant qu'il n'est pas fermé : une invitation, jamais un blocage. Fermé, il ne revient
/// qu'au lancement suivant.
struct BandeauMiseAJour: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit
    @Environment(Parcours.self) private var parcours: Parcours?

    private var proposee: Bool {
        parcours?.miseAJourEcartee == false
            && MiseAJour.proposee(
                installee: SourceDeLApp.version(), minimale: parcours?.ouverteAJour?.versionMinimale)
    }

    var body: some View {
        if proposee, let fiche = MiseAJour.fiche {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: MiseAJour.invitation).foregroundStyle(palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Link(MiseAJour.mettreAJour, destination: fiche)
                        .fontWeight(.semibold)
                        .frame(minHeight: Mise.cible)
                        .tint(palette.primary)
                        .accessibilityIdentifier("bandeau.mise-a-jour.lien")
                }
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    withAnimation(mouvementReduit ? nil : .snappy) { parcours?.miseAJourEcartee = true }
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(palette.textMuted)
                        .frame(minWidth: Mise.cible, minHeight: Mise.cible)
                }
                .accessibilityLabel(Text(verbatim: MiseAJour.fermer))
                .accessibilityIdentifier("bandeau.mise-a-jour.fermer")
            }
            .padding(.top, 8)
            .padding(.leading, Mise.marge)
            .padding(.trailing, 4)
            .background(palette.surface)
            .overlay(alignment: .bottom) { palette.border.frame(height: 1) }
        }
    }
}
