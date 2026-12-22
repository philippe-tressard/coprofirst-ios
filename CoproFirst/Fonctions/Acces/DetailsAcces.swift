// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Sous la ligne d'un badge ou d'une télécommande détenu : « Chez le locataire », le lot, la date
/// de la dernière modification (`MesAcces.svelte`, coprofirst#3849, 21/12/2026). La note du conseil
/// pour l'occupant a sa vue, `NoteDuConseil`, sous la personne extérieure — comme sa ligne au site.
///
/// « Chez le locataire » ne se dit qu'à qui n'est pas ce locataire, chez qui tous ses badges le
/// sont : l'écran le décide (`montrerRemise`, `!$isLocataire` du site), cette vue ne lit aucun rôle.
/// La date se montre sans son auteur, qui reste au conseil.
struct DetailsAcces: View {
    let acces: AccesDetenu
    let montrerRemise: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        if montrerRemise, acces.chezLocataire == true {
            PastilleTeinte(libelle: TextesAcces.chezLeLocataire, badge: "badge-blue", compacte: true)
                .accessibilityIdentifier("acces.locataire.\(acces.id)")
        }
        if acces.lotLibelle?.nulSiVide != nil || acces.modifieLe != nil {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { mentions }
                VStack(alignment: .leading, spacing: 4) { mentions }
            }
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
        }
    }

    @ViewBuilder
    private var mentions: some View {
        if let lot = acces.lotLibelle?.nulSiVide {
            Label(lot, systemImage: "house")
                .elementIdentifie("acces.lotDe.\(acces.id)", lu: lot)
        }
        if let modifie = acces.modifieLe {
            Text(TextesAcces.modifieLe(FormatsDuSite.dateCourte(modifie)))
                .accessibilityIdentifier("acces.modifie.\(acces.id)")
        }
    }
}

/// « Note du conseil syndical : » et la note qu'il écrit POUR l'occupant (`note_occupant`,
/// `LigneNoteAcces` du site, libellé visible) — jamais le commentaire du conseil, qui reste à lui.
struct NoteDuConseil: View {
    let note: String
    let id: Int
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "note.text")
                .foregroundStyle(palette.textMuted)
                .accessibilityHidden(true)
            Text("\(Text(TextesAcces.noteDuConseil).fontWeight(.semibold)) \(note)")
                .foregroundStyle(palette.text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("acces.note.\(id)")
    }
}
