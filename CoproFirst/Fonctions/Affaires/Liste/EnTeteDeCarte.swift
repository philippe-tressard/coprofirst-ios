// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La première ligne d'une carte de Dossiers : la date, « Urgent », le nombre de suites
/// (coprofirst#3853), qui a la main (#819), et le numéro au bord droit.
///
/// Tout sur une ligne tant que tout y tient en entier. Sinon la date et le numéro gardent leur
/// place, et les marques passent dessous, de l'une à l'autre : jamais un mot coupé (« Syn-dic »,
/// « Ur-gent », #839). Aux tailles d'accessibilité, une colonne.
struct EnTeteDeCarte: View {
    let date: String
    let urgente: Bool
    let suites: Int
    /// La teinte de la nature du dossier (`--nature-fort` du site).
    let teinte: Color
    let main: QuiALaMain?
    let numero: String
    /// La langue du mot « suites », pour un test ; la langue appliquée sinon.
    var langue: Langue?
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var tailleTexte

    var body: some View {
        if tailleTexte.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                dateDuDossier
                marques
                // Entier dans la colonne la plus étroite aussi : réduit, mais là seulement, plutôt que
                // coupé à son tiret.
                ViewThatFits(in: .horizontal) {
                    numeroDuDossier
                    numeroDuDossier.lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    dateDuDossier
                    marques
                    Spacer(minLength: 0)
                    numeroDuDossier
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        dateDuDossier
                        Spacer(minLength: 0)
                        numeroDuDossier.fixedSize()
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { marques }
                        RangeesQuiPassent(espacement: 8) { marques }
                    }
                }
            }
        }
    }

    private var dateDuDossier: some View {
        Text(date)
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
    }

    @ViewBuilder private var marques: some View {
        if urgente {
            Text("Urgent")
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.danger)
        }
        PastilleSuites(nombre: suites, teinte: teinte, langue: langue)
        PastilleDeLaMain(main: main)
    }

    private var numeroDuDossier: some View {
        Text(numero)
            .font(.caption.monospacedDigit())
            .foregroundStyle(palette.textMuted)
    }
}
