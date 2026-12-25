// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'onglet « Mes lots » : la vue dépend de ce que l'on est, comme sur le site
/// (`mon-lot/+page.svelte`) — locataire, bailleur, ou la vue de tous les autres.
struct OngletLots: View {
    let etat: EtatAcces
    let installation: Installation
    let service: any ServiceAcces
    let relire: () async -> Void

    var body: some View {
        if etat.lots.isEmpty && !etat.droits.locataire {
            NoteAcces(
                titre: TextesAcces.aucunLot,
                texte: "\(TextesAcces.aucunLotDetail)\n\n\(TextesAcces.aucunLotAide)",
                pictogramme: "house")
        } else if etat.droits.locataire {
            LotsDuLocataire(
                locations: etat.locations, bail: etat.bail, lots: etat.lots,
                historiques: HistoriquesDesBaux(service, vusPar: .locataire, dans: installation), relire: relire)
        } else if etat.droits.bailleur {
            LotsDuBailleur(
                lots: etat.lots, bauxActifs: etat.bauxLus ? etat.bauxActifs : nil, echec: etat.echecDesBaux,
                relire: relire)
        } else {
            LotsStandard(lots: etat.lots)
        }
    }
}

/// La note qui tient la place du tableau des charges (calculé dans le front du site).
struct ChargesSurLeSite: View {
    var body: some View {
        NoteAcces(titre: TextesAcces.charges, texte: TextesAcces.chargesSurLeSite, pictogramme: "chart.pie")
    }
}

/// Vue standard : un sélecteur de lot s'il y en a plusieurs, puis sa carte.
struct LotsStandard: View {
    let lots: [LotDuCompte]
    @State private var choisi: Int?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if lots.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    Text(TextesAcces.lotAffiche).styleLibelle()
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(lots) { lot in
                                Pastille(libelle: lot.intitule, retenue: lot.id == selection?.id) {
                                    withAnimation(.snappy(duration: 0.2)) { choisi = lot.id }
                                }
                                .accessibilityIdentifier("acces.lot.\(lot.id)")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .sensoryFeedback(.selection, trigger: choisi)
                }
            }
            ChargesSurLeSite()
            if let lot = selection {
                Carte {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(lot.intitule)
                            .font(.titre(.title3))
                            .foregroundStyle(palette.text)
                            .accessibilityAddTraits(.isHeader)
                        CaracteristiquesDuLot(
                            lot: lot,
                            avant: [
                                (Langue.texte("Lot"), lot.numero),
                                (Langue.texte("Bâtiment"), lot.batimentNom ?? FormatsDuSite.tiret),
                            ])
                        PlanDuLot(lot: lot.id)
                    }
                }
                .id(lot.id)
                .transition(.opacity)
            }
        }
    }

    private var selection: LotDuCompte? { lots.first { $0.id == choisi } ?? lots.first }
}

/// Vue bailleur (`LotsBailleur.svelte`) : ses lots, occupés ou vacants, et ses locataires.
struct LotsDuBailleur: View {
    let lots: [LotDuCompte]
    /// `nil` : pas lus — aucun lot ne se dit alors occupé ni vacant.
    let bauxActifs: [Bail]?
    let echec: String?
    let relire: () async -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        let vacants = bauxActifs == nil ? [] : lots.filter { bail(du: $0) == nil }
        VStack(alignment: .leading, spacing: 12) {
            if let echec { BauxIllisibles(phrase: echec, relire: relire) }
            ChargesSurLeSite()
            Intertitre(titre: TextesAcces.lotsPossedes, compte: lots.count)
            ForEach(lots) { lot in
                let bail = bail(du: lot)
                CarteLot(lot: lot) {
                    if bauxActifs != nil {
                        PastilleTeinte(
                            libelle: bail == nil ? TextesAcces.vacant : TextesAcces.occupe,
                            badge: bail == nil ? "badge-gray" : "badge-green", compacte: true)
                    }
                } pied: {
                    if let bail {
                        Label(bail.nomLocataire, systemImage: "person")
                            .font(.subheadline)
                            .foregroundStyle(palette.textMuted)
                    }
                }
            }
            // Sous la liste : une carte de lot est trop étroite pour qu'on y lise le plan.
            PlanDesLotsSitues(lots: lots.map { (id: $0.id, nom: $0.intitule) })
            let groupes = GroupesDeBaux.parLocataire(bauxActifs ?? [])
            if !groupes.isEmpty {
                Intertitre(titre: TextesAcces.locataires, compte: groupes.count)
                ForEach(groupes, id: \.cle) { groupe in
                    CarteDeBaux(locataire: groupe, rendu: .bailleur) { bail in
                        PeriodeDuBail(bail: bail, lot: lots.first { $0.id == bail.lotId })
                    }
                }
            }
            if !vacants.isEmpty {
                Intertitre(titre: TextesAcces.lotsVacants, compte: vacants.count)
                Text(TextesAcces.lotsVacantsAide).font(.subheadline).foregroundStyle(palette.textMuted)
            }
        }
    }

    private func bail(du lot: LotDuCompte) -> Bail? { bauxActifs?.first { $0.lotId == lot.id } }
}

/// Un bail dans la carte de son locataire, vu du bailleur : le lot, puis la période.
private struct PeriodeDuBail: View {
    let bail: Bail
    let lot: LotDuCompte?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let lot {
                Text(lot.intitule).font(.subheadline.weight(.medium))
            }
            Text(periode(bail)).font(.subheadline).foregroundStyle(palette.textMuted)
        }
    }

    private func periode(_ bail: Bail) -> String {
        var texte =
            bail.entreeConnue
            ? Langue.texte("Depuis le \(FormatsDuSite.dateCourte(bail.dateEntree))")
            : "\(TextesAcces.entree) \(TextesAcces.nonRenseignee)"
        if bail.dateSortiePrevue != nil {
            let sortie = FormatsDuSite.dateCourte(bail.dateSortiePrevue)
            texte += Separateur.point + Langue.texte("Sortie prévue \(sortie)")
        }
        return texte
    }
}

/// Un courriel et un téléphone, touchables (`mailto:`, `tel:`).
struct CoordonneesView: View {
    var titre: String?
    let email: String?
    let telephone: String?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let titre { Text(titre).font(.subheadline.weight(.semibold)).foregroundStyle(palette.text) }
            if let email, let lien = LienDeContact.courriel(email) {
                Link(destination: lien) { Label(email, systemImage: "envelope") }
                    .font(.subheadline)
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
            if let telephone, let lien = LienDeContact.appel(telephone) {
                Link(destination: lien) { Label(telephone, systemImage: "phone") }
                    .font(.subheadline)
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
        }
        .tint(palette.primary)
    }
}

/// Ses baux n'ont pas pu être lus : la phrase, et « Réessayer ».
struct BauxIllisibles: View {
    let phrase: String
    let relire: () async -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(TextesAcces.bauxIllisibles).font(.headline).foregroundStyle(palette.text)
            MessageErreur(texte: phrase) { Task { await relire() } }
        }
    }
}
