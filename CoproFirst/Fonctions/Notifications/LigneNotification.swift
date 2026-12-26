// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une alerte de la cloche, dans l'ordre demandé le 25/12/2026 (#809) : le point des non lues,
/// l'icône de son type et le titre, ses pastilles, puis trois lignes de texte au plus.
struct LigneNotification: View {
    /// Les lignes de texte d'une alerte fermée ; aux tailles d'accessibilité, aucune coupe : trois
    /// lignes n'y tiennent que dix mots.
    static let lignes = 3

    let notification: NotificationRecue
    /// Le toucher ouvre un écran : un chevron le dit, comme dans une liste d'iOS.
    var ouvre = false
    /// Le texte entier : une alerte que rien n'ouvre et qu'on a touchée, ou l'appui long.
    var entiere = false
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Circle()
                .fill(notification.lue ? Color.clear : palette.primary)
                .frame(width: 9, height: 9)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { titre; Spacer(minLength: 4); date }
                    VStack(alignment: .leading, spacing: 4) { titre; date }
                }
                if !notification.pastilles.isEmpty {
                    FlowCapsules {
                        ForEach(notification.pastilles, id: \.self) {
                            PastilleTeinte(libelle: $0.texte, badge: $0.teinte, compacte: true)
                        }
                    }
                }
                texte
                    .font(.subheadline)
                    .foregroundStyle(palette.textMuted)
                    .tint(palette.primary)
            }
            if ouvre {
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textMuted)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .opacity(notification.lue ? 0.7 : 1)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(notification.lue ? "" : "Non lue")
        .accessibilityHint(ouvre ? TextesNotifications.ouvrir : notification.lue ? "" : TextesNotifications.marquerLu)
    }

    @ViewBuilder
    private var texte: some View {
        if entiere {
            Text(TexteDuSite.riche(notification.corps))
        } else {
            Text(TexteDuSite.apercu(notification.corps)).lineLimit(taille.isAccessibilitySize ? nil : Self.lignes)
        }
    }

    private var titre: some View {
        let type = TypeNotification.de(notification.type)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: Pictogrammes.symbole(type.pictogramme))
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
                .accessibilityLabel(type.libelle)
            Text(notification.titre)
                .font(.body.weight(notification.lue ? .regular : .semibold))
                .foregroundStyle(palette.text)
                // Sous `ViewThatFits`, le titre perdait une ligne dès que le texte, plus bas, était coupé (#834).
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var date: some View {
        Text(notification.quand())
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(palette.textMuted)
    }
}

/// Le texte entier d'une alerte, au-dessus de la liste, à l'appui long (#809).
struct ApercuDeLAlerte: View {
    let notification: NotificationRecue
    /// L'aperçu du système se dessine hors de la vue : la palette de la résidence se passe.
    let palette: Palette

    var body: some View {
        LigneNotification(notification: notification, entiere: true)
            .padding(Mise.marge)
            .background(palette.surface)
            .environment(\.palette, palette)
    }
}

extension NotificationRecue {
    /// Ce que la cloche montre sous le titre : les pastilles servies, et « Urgent » quand aucune ne le
    /// dit déjà — elles parlent du dossier, qui a pu cesser de l'être depuis l'alerte.
    var pastilles: [Etiquette] {
        let servies = etiquettes ?? []
        guard urgente, !servies.contains(where: { $0.teinte == Self.teinteUrgente }) else { return servies }
        return [Etiquette(texte: TextesNotifications.urgent, teinte: Self.teinteUrgente)] + servies
    }

    private static let teinteUrgente = "badge-red"

    /// La ligne grisée d'une cloche qui charge.
    static let squelette = NotificationRecue(
        id: 0, type: "",
        titre: "Une alerte de la résidence",  // langue : squelette masqué (redacted), jamais lu
        corps: "Son texte se charge, sur deux lignes.",  // langue : squelette masqué (redacted), jamais lu
        lue: true, urgente: false, creeLe: .now)
}
