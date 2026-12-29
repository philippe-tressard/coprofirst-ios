// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La première ligne de la fiche d'un dossier : ce qu'il est, ses marques, et son état au bord droit.
///
/// Tout sur une ligne tant que tout y tient en entier. Sinon les éléments passent à la ligne, de
/// l'un à l'autre : au très grand texte, « Urgent » s'écrivait une lettre par ligne (#882). La règle
/// de l'en-tête des cartes (`EnTeteDeCarte`, #839).
struct PremiereLigneDeFiche: View {
    let affaire: DetailAffaire
    @Environment(\.palette) private var palette
    /// À côté d'une liste, la fiche n'a pas de barre : son numéro passe dans l'en-tête.
    @Environment(\.dansLaColonneDeFiche) private var dansLaColonne

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // Chacun à sa largeur entière : juste assez large, la rangée partageait sa place à parts
            // égales, blanc compris, et coupait un mot qui tenait.
            HStack(spacing: 8) {
                Group { marques }.fixedSize()
                Spacer(minLength: 0)
                etat.fixedSize()
            }
            FlowEtiquettes(espace: 8) {
                marques
                etat
            }
        }
    }

    @ViewBuilder private var marques: some View {
        Text(affaire.estActualite ? "Actualité" : "Dossier")
            .font(.caption.weight(.bold))
            .foregroundStyle(affaire.estActualite ? palette.primary : palette.filRouge)
        if affaire.urgente {
            Label("Urgent", systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.danger)
        }
        if affaire.epingle {
            Image(systemName: "pin.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.primary)
                .accessibilityLabel(OptionAffaire.toutes.first { $0.cle == "epingle" }?.etat ?? "")
        }
        if affaire.archivee {
            Label("Archivé", systemImage: "archivebox")
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.textMuted)
        }
        if dansLaColonne {
            Text(affaire.numero)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("affaire.numero")
        }
    }

    @ViewBuilder private var etat: some View {
        if let etat = affaire.etat { PastilleStatut(etat) }
    }
}
