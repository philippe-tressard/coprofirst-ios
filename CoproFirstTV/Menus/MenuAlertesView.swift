// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Le menu Alertes (#582) : toute la cloche du compte, lue ou non, dans les sections de la
/// cloche de l'iPhone et du site (« Aujourd'hui », « Hier », « Plus anciennes », au jour de Paris).
/// À gauche, une ligne par alerte ; à droite, celle qui a le focus, lue ; un clic l'ouvre en
/// plein écran. La TV ne marque rien lu (portée « tv », lecture seule) : on les lit dans l'app.
struct MenuAlertesView: View {
    let diffusion: DiffusionDuFil
    let navigation: NavigationTV
    @FocusState private var focus: String?
    @Environment(\.palette) private var palette

    var body: some View {
        let cloche = diffusion.fil.cloche
        PageDuHall(residence: diffusion.residence.nom, identifiant: "hall.menu.alertes") {
            if cloche.isEmpty {
                ContentUnavailableView(
                    EcranDeHall.aucuneAlerte, systemImage: "bell",
                    description: Text(EcranDeHall.aucuneAlerteMessage)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: MiseTV.joint * 2) {
                    liste(cloche)
                        .frame(width: MiseTV.listeDesAlertes)
                    if let alerte = cloche.first(where: { TuileDuHall.alerte($0).id == focus }) ?? cloche.first {
                        apercu(alerte)
                    }
                }
            }
        }
        .focusEstUnGeste(focus, navigation)
    }

    private func liste(_ cloche: [NotificationRecue]) -> some View {
        let sections = NotificationRecue.sections(cloche)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(EcranDeHall.alertes)
                Spacer(minLength: MiseTV.joint)
                Text(TextesNotifications.nonLues(diffusion.fil.alertes.count)).monospacedDigit()
            }
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .foregroundStyle(palette.info)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: MiseTV.joint) {
                    section(TextesNotifications.aujourdhui, sections.aujourdhui)
                    section(TextesNotifications.hier, sections.hier)
                    section(TextesNotifications.anciennes, sections.anciennes)
                }
                // La place du soulèvement de la ligne qui a le focus : il ne se coupe pas aux bords.
                .padding(MiseTV.joint)
            }
            .scrollClipDisabled()
        }
    }

    @ViewBuilder
    private func section(_ titre: String, _ alertes: [NotificationRecue]) -> some View {
        if !alertes.isEmpty {
            Text(titre)
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(palette.textMuted)
            ForEach(alertes) { alerte in
                let tuile = TuileDuHall.alerte(alerte)
                BoutonDeTuile(tuile: tuile, diffusion: diffusion, focus: $focus, prefixe: "hall.alertes") {
                    navigation.ouvrir(tuile)
                }
            }
        }
    }

    /// L'alerte qui a le focus, lue sans ouvrir : son texte se coupe au bas du cadre — un clic
    /// l'ouvre entière, qui défile.
    private func apercu(_ alerte: NotificationRecue) -> some View {
        VStack(alignment: .leading, spacing: MiseTV.joint) {
            AlerteLueView(alerte: alerte)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            Text(EcranDeHall.lireEnEntier).font(.caption).foregroundStyle(palette.textMuted)
        }
        .padding(MiseTV.dedans * 1.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.surface, in: .rect(cornerRadius: MiseTV.rayon, style: .continuous))
        .padding(.vertical, MiseTV.joint)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.alertes.apercu")
    }
}

/// Une ligne du menu Alertes : non lue, un point bleu et le titre en gras ; une alerte urgente
/// en rouge ; puis son type et quand (`NotificationRecue.quand`, la règle de la cloche).
struct LigneDAlerte: View {
    let alerte: NotificationRecue
    @Environment(\.palette) private var palette

    var body: some View {
        let type = TypeNotification.de(alerte.type)
        HStack(alignment: .center, spacing: 16) {
            Circle()
                .fill(alerte.lue ? Color.clear : palette.info)
                .frame(width: 12, height: 12)
                .accessibilityLabel(EcranDeHall.nonLue)
                .accessibilityHidden(alerte.lue)
            Image(systemName: Pictogrammes.symbole(type.pictogramme))
                .foregroundStyle(alerte.urgente ? palette.danger : palette.info)
            VStack(alignment: .leading, spacing: 4) {
                Text(alerte.titre)
                    .font(.headline.weight(alerte.lue ? .medium : .bold))
                    .foregroundStyle(alerte.urgente ? palette.danger : palette.text)
                    .lineLimit(1)
                Text("\(type.libelle)\(Separateur.point)\(alerte.quand())")
                    .font(.caption)
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MiseTV.dedans)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
    }
}

/// Une alerte lue : son type, son titre, quand, puis son texte entier — à droite du menu Alertes,
/// et ouverte en plein écran (`ContenuDeLecture`).
struct AlerteLueView: View {
    let alerte: NotificationRecue
    @Environment(\.palette) private var palette

    var body: some View {
        let type = TypeNotification.de(alerte.type)
        VStack(alignment: .leading, spacing: 18) {
            EnTeteDeTuile(libelle: type.libelle, icone: type.pictogramme)
                .foregroundStyle(alerte.urgente ? palette.danger : palette.info)
            Text(alerte.titre).font(.titre(.title2)).foregroundStyle(alerte.urgente ? palette.danger : palette.text)
            Text(FormatsDuSite.dateHeure(alerte.creeLe)).font(.headline).foregroundStyle(palette.textMuted)
            TexteRiche(html: alerte.corps)
                .font(.body)
                .tint(palette.primary)
                .frame(maxWidth: MiseTV.mesure, alignment: .leading)
        }
        .foregroundStyle(palette.text)
    }
}
