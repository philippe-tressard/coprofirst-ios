// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les lots et les baux d'une personne (`SectionsLotsEtBaux.svelte`) : les mêmes sur sa fiche, qu'elle ait un
/// compte ou non (#765).
struct SectionsLotsEtBaux: View {
    let lots: [LotDeFiche]
    let baux: [BailDeFiche]
    let source: SourceDesFiches
    /// Ceux que son nom ne suffit pas à lui attribuer : sur la fiche d'un compte actif, lue par le conseil.
    var aRattacher: LotsDuNomARattacher?

    var body: some View {
        SectionDeFiche(
            titre: TextesFiches.lotsEtLiens, compte: lots.count, vide: lots.isEmpty,
            messageVide: TextesFiches.aucunLotRattache
        ) {
            ForEach(lots) { lot in CarteDuLotLie(lot: lot, source: source) }
        }
        aRattacher
        // « Ma fiche » seule donne les étages (`avecMesEtages`) : une fiche du conseil n'en montre pas encore.
        PlansDesLots(lots: lots.map { (id: $0.id, nom: $0.nom) })
        SectionBaux(baux: baux, source: source)
    }
}

/// Un lot de la personne : son nom ouvre la fiche du lot ; tous ses occupants et, quand il n'est pas à elle
/// seule, ses copropriétaires s'y lisent et s'ouvrent.
private struct CarteDuLotLie: View {
    let lot: LotDeFiche
    let source: SourceDesFiches
    @Environment(\.palette) private var palette

    var body: some View {
        CarteQuiOuvre(
            etape: .fiche(.lot(lot.id)), noms: lot.noms, source: source, identifiant: "fiche.lien.lot.\(lot.id)"
        ) { avecNoms in
            VStack(alignment: .leading, spacing: 6) {
                FlowCapsules {
                    Text(lot.nom).font(.headline).foregroundStyle(palette.text)
                    if let lien = lot.lien { PastilleTeinte(libelle: lien, badge: "badge-blue", compacte: true) }
                }
                if let situation = SituationDeFiche.ligne(lot.type, lot.situation) {
                    Text(situation).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                if avecNoms {
                    noms(TextesFiches.occupant, lot.occupants)
                    noms(TextesFiches.coproprietaire, lot.coproprietaires)
                }
            }
        }
    }

    @ViewBuilder private func noms(_ libelle: String, _ personnes: [PersonneDeFiche]) -> some View {
        if !personnes.isEmpty {
            LigneFiche(libelle: libelle, valeur: personnes.map(\.nomSitue).joined(separator: "\n"))
        }
    }
}

extension LotDeFiche {
    var noms: [NomDeFiche] {
        occupants.map { NomDeFiche(libelle: TextesFiches.occupant, personne: $0) }
            + coproprietaires.map { NomDeFiche(libelle: TextesFiches.coproprietaire, personne: $0) }
    }
}
