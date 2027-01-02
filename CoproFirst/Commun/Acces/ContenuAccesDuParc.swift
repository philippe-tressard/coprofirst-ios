// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Un accès du parc : son code, son type et son état, puis qui le porte — ou la personne
/// extérieure qui l'a en main (#720) —, pour quel lot, et ce qu'il ouvre. Sans surface : la carte
/// du porteur (Espace CS, #929) ou celle d'une fiche (`CarteQuiOuvre`) la donne.
struct ContenuAccesDuParc: View {
    let acces: AccesDuParc
    /// Faux quand la fiche nomme les porteurs un par un, dessous (#755).
    var avecPorteur = true
    @Environment(\.palette) private var palette

    var body: some View {
        let ouvre = acces.lieu
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { entete }
                VStack(alignment: .leading, spacing: 4) { entete }
            }
            if avecPorteur, !acces.porteurNom.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { porteur }
                    VStack(alignment: .leading, spacing: 4) { porteur }
                }
            }
            if let personne = acces.personneExterieure {
                // La personne extérieure à qui le lot l'a confié (#720) : sous le porteur, comme
                // dans la colonne Porteur du site (`TableParcAcces.svelte`).
                MentionPersonneExterieure(personne: personne)
            }
            if let lot = acces.lotLibelle {
                Label(lot, systemImage: "house").font(.subheadline).foregroundStyle(palette.textMuted)
            }
            if ouvre != nil || acces.exceptionCS {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { lieu(ouvre) }
                    VStack(alignment: .leading, spacing: 4) { lieu(ouvre) }
                }
            }
            if let chezQui = acces.chezQui {
                Text(chezQui).font(.footnote).foregroundStyle(palette.textMuted)
            }
            if let modification = TextesBadgesCS.modification(le: acces.modifieLe, par: acces.modifiePar) {
                // La dernière modification, comme la colonne du site (`TableParcAcces.svelte`, #719).
                Text(modification).font(.footnote).foregroundStyle(palette.textMuted)
            }
            if let commentaire = acces.commentaire {
                // Le commentaire du conseil — lu par lui seul (`TableParcAcces.svelte`).
                Label(commentaire, systemImage: "text.bubble")
                    .font(.footnote).foregroundStyle(palette.textMuted)
                    .accessibilityLabel(TextesBadgesCS.commentaire)
                    .accessibilityValue(commentaire)
            }
            if let note = acces.noteOccupant {
                // Celle que l'occupant lira, sous la précédente et nommée : les deux ne s'adressent pas au même.
                Label {
                    Text("\(Text(TextesBadgesCS.pourLOccupant).fontWeight(.semibold)) \(note)")
                } icon: {
                    Image(systemName: "note.text")
                }
                .font(.footnote).foregroundStyle(palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Le nom servi, et « Sans compte » (#659) ou « Prestataire » (coprofirst-ios#690) en
    /// pastille grise quand le serveur le dit — `TableParcAcces.svelte` du site.
    @ViewBuilder
    private var porteur: some View {
        Label(acces.porteurNom, systemImage: acces.parUnPrestataire ? "wrench.and.screwdriver" : "person")
            .font(.subheadline).foregroundStyle(palette.text)
        if acces.porteurSansCompte {
            PastilleTeinte(libelle: TextesBadgesCS.sansCompte, badge: "badge-gray", compacte: true)
        }
        if acces.parUnPrestataire {
            PastilleTeinte(libelle: TextesBadgesCS.prestataire, badge: "badge-gray", compacte: true)
        }
    }

    /// Ce qu'il ouvre, puis « Exception CS » en pastille orange quand le conseil l'a décidé
    /// (#3702) : ce qu'il ouvre s'écarte exprès de la règle de la copropriété.
    @ViewBuilder
    private func lieu(_ ouvre: String?) -> some View {
        if let ouvre {
            Label(ouvre, systemImage: "door.left.hand.open").font(.subheadline).foregroundStyle(palette.textMuted)
        }
        if acces.exceptionCS {
            PastilleTeinte(libelle: TextesBadgesCS.exceptionCS, badge: "badge-orange", compacte: true)
        }
    }

    @ViewBuilder
    private var entete: some View {
        Text(acces.code).font(.headline.monospaced()).foregroundStyle(palette.text)
        Text(acces.type.libelle).font(.subheadline).foregroundStyle(palette.textMuted)
        Spacer(minLength: 0)
        let statut = LibellesAcces.statutAcces(acces.statut)
        PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
    }
}
