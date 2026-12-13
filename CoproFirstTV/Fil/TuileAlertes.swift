// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La zone « Alertes » de la TV du compte (#443) : les alertes de la cloche qui attendent d'être
/// lues, réunies en UNE tuile au début de la rangée du haut — aucune rangée de plus, la grille de
/// la maquette 5.2 reste entière. Chacune avec le pictogramme de son type (`TypeNotification`,
/// généré) ; une alerte urgente en rouge. tvOS n'a pas de bannière : la cloche se lit ici.
/// La TV ne peut pas les marquer lues (portée « tv », lecture seule) : on les lit dans l'app.
struct TuileAlertes: View {
    let alertes: [NotificationRecue]
    /// Ouverte (`ContenuDeLecture`, #582) : chaque alerte avec son texte.
    var agrandie = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: agrandie ? MiseTV.joint : 12) {
            HStack(alignment: .firstTextBaseline) {
                EnTeteDeTuile(libelle: EcranDeHall.alertes, icone: "bell")
                Spacer(minLength: 8)
                Text(TextesNotifications.nonLues(alertes.count)).font(.caption.weight(.bold).monospacedDigit())
            }
            .foregroundStyle(palette.info)
            if agrandie {
                lignes(alertes, details: true)
                Spacer(minLength: 0)
            } else {
                // Avec leur texte quand la tuile le tient, leurs titres sinon, puis les premières
                // et « +N » — tout se lit à l'ouverture, comme les épinglés.
                ViewThatFits(in: .vertical) {
                    lignes(alertes, details: true)
                    lignes(alertes, details: false)
                    ForEach(Array(stride(from: alertes.count - 1, through: 1, by: -1)), id: \.self) { montrees in
                        lignes(Array(alertes.prefix(montrees)), details: false, reste: alertes.count - montrees)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                Text(EcranDeHall.lireDansLApp).font(.caption).foregroundStyle(palette.textMuted).lineLimit(1)
            }
        }
        .foregroundStyle(palette.text)
    }

    private func lignes(_ alertes: [NotificationRecue], details: Bool, reste: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: agrandie ? 18 : 10) {
            ForEach(alertes) { alerte in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: Pictogrammes.symbole(TypeNotification.de(alerte.type).pictogramme))
                        .foregroundStyle(alerte.urgente ? palette.danger : palette.info)
                        .accessibilityLabel(TypeNotification.de(alerte.type).libelle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(alerte.titre)
                            .font(agrandie ? .titre(.title3) : .headline)
                            .foregroundStyle(alerte.urgente ? palette.danger : palette.text)
                            .lineLimit(agrandie ? nil : 1)
                        if details {
                            Text(TexteDuSite.apercu(alerte.corps))
                                .font(agrandie ? .body : .subheadline)
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(agrandie ? nil : 2)
                        }
                    }
                }
            }
            if reste > 0 {
                Text(EcranDeHall.autresAlertes(reste)).font(.callout.weight(.semibold)).foregroundStyle(palette.info)
            }
        }
    }
}
