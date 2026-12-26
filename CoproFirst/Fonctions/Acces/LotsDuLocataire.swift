// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Vue locataire (`LotsLocataire.svelte`) : ses baux, une carte par propriétaire, en lecture — le lot, les badges
/// confiés, l'inventaire, l'historique ; les terminés aux Archives, les supprimés ; puis ses lots (#767). D'une
/// résidence sous le contrat 4.5.0, le seul bail que `mon-bail` sert. Au contrat 4.18.0, il commente ses baux, rend un
/// lot, et voit aussi ceux qu'il loue sans bail à côté de ses baux (#820).
struct LotsDuLocataire: View {
    let locations: LocationsLues
    let bail: BailDuLocataire?
    let lots: [LotDuCompte]
    /// `nil` sous la porte.
    let historiques: HistoriquesDesBaux?
    /// `nil` sous la porte.
    let retours: RetoursDeLots?
    let relire: () async -> Void
    @State private var archives = false
    @Environment(\.palette) private var palette

    var body: some View {
        let loues = lots.filter(\.loue)
        let possedes = lots.filter { !$0.loue }
        VStack(alignment: .leading, spacing: 12) {
            switch locations {
            case .nonServies:
                if let bail {
                    Intertitre(titre: TextesAcces.lotLoue)
                    carteDuBail(bail)
                } else {
                    sansBail(loues)
                }
            case .illisibles(let phrase):
                Text(TextesAcces.bailIllisible).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: phrase) { Task { await relire() } }
                lotsLoues(loues)
            case .lues(let toutes):
                let enCours = toutes.filter(\.bail.enCours)
                if !enCours.isEmpty {
                    Intertitre(titre: enCours.count > 1 ? TextesAcces.lotsLoues : TextesAcces.lotLoue)
                    cartes(enCours)
                } else if loues.isEmpty {
                    sansBail(loues)
                }
                auxArchives(toutes)
                // Le parking loué sans bail se lit à côté du logement que son bail montre déjà.
                if enCours.isEmpty {
                    lotsLoues(loues)
                } else if retours != nil {
                    lotsLoues(
                        loues.filter { lot in !enCours.contains { $0.lot.id == lot.id } },
                        titre: TextesRetourDeLot.autresLotsLoues)
                }
            }
            if !possedes.isEmpty {
                Intertitre(titre: TextesAcces.lotsEnPropriete, compte: possedes.count)
                ChargesSurLeSite()
                ForEach(possedes) { carteAvecPlan($0) }
            }
        }
    }

    /// Sans bail, un lot loué se lit sur son lien ; sans l'un ni l'autre, à qui le demander.
    @ViewBuilder private func sansBail(_ loues: [LotDuCompte]) -> some View {
        if loues.isEmpty {
            NoteAcces(
                titre: TextesAcces.aucunBailActif,
                texte: "\(TextesAcces.aucunBailActifAide)\n\n\(TextesAcces.questionsLocationSurLeSite)",
                pictogramme: "key")
        } else {
            lotsLoues(loues)
        }
    }

    @ViewBuilder private func lotsLoues(_ loues: [LotDuCompte], titre: String = TextesAcces.lotsLoues) -> some View {
        if !loues.isEmpty {
            Intertitre(titre: titre, compte: loues.count)
            ForEach(loues) { carteAvecPlan($0) }
        }
    }

    private func carteAvecPlan(_ lot: LotDuCompte) -> some View {
        CarteLot(lot: lot) {
            EmptyView()
        } pied: {
            if lot.loue, let retours { RendreCeLot(lot: lot.id, nom: lot.intitule, retours: retours) }
            PlanDuLot(lot: lot.id)
        }
    }

    @ViewBuilder private func auxArchives(_ toutes: [Location]) -> some View {
        let termines = toutes.filter(\.bail.termine)
        if !termines.isEmpty {
            ArchivesRepliees(
                titre: TextesAcces.archives(termines.count), ouvert: $archives, identifiant: "acces.locations.archives"
            ) { cartes(termines) }
        }
        if let historiques { BauxSupprimes(historiques: historiques, version: toutes.map(\.id)) }
        if let retours { LotsRendus(retours: retours) }
    }

    /// La carte des baux du conseil et du bailleur, vue de l'autre côté : un propriétaire, et les lots qu'il loue
    /// à ce compte.
    private func cartes(_ locations: [Location]) -> some View {
        ForEach(GroupesDeBaux.par(locations, cle: \.cleProprietaire), id: \.cle) { groupe in
            let premier = groupe.baux[0]
            CarteDeBaux(
                personne: premier.proprietaire, statut: premier.bail.statut, baux: groupe.baux, rendu: .location
            ) { location in
                BlocDeBail(
                    bail: location.bail, lot: location.lot, plusieurs: groupe.baux.count > 1,
                    historique: historiques.map(HistoriqueSousLeBail.duBail), badges: location.badges, retours: retours
                ) {
                    CaracteristiquesDuLot(lot: location.lot)
                    PlanDuLot(lot: location.bail.enCours ? location.lot.id : nil)
                    if location.bail.enCours {
                        LignesDeBadges(
                            bail: location.id, acces: location.badges, vide: TextesAcces.aucunBadgeConfie
                        ) { _ in EmptyView() }
                    }
                }
            }
        }
    }

    /// Le bail unique d'une résidence sous le contrat 4.5.0.
    private func carteDuBail(_ bail: BailDuLocataire) -> some View {
        let lot = LotDuCompte(
            id: bail.id, numero: bail.lotNumero ?? FormatsDuSite.tiret, type: bail.lotType,
            typeAppartement: bail.lotTypeAppartement, etage: bail.lotEtage, superficie: bail.lotSuperficie,
            batimentNom: bail.lotBatimentNom, etageLibelle: bail.lotEtageLibelle, nomServi: bail.lotNom)
        var apres = [(Langue.texte("Entrée"), EntreeDuBail.lue(bail.dateEntree, connue: bail.entreeConnue))]
        if bail.dateSortiePrevue != nil {
            apres.append((Langue.texte("Sortie prévue"), FormatsDuSite.dateCourte(bail.dateSortiePrevue)))
        }
        let statut = LibellesAcces.statutBail(bail.statut)
        let proprietaire = bail.nomBailleur
        return Carte {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(lot.intitule).font(.headline).foregroundStyle(palette.text)
                    Spacer(minLength: 8)
                    PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                }
                CaracteristiquesDuLot(
                    lot: lot, avant: [(Langue.texte("Bâtiment"), bail.lotBatimentNom ?? FormatsDuSite.tiret)])
                ForEach(Array(apres.enumerated()), id: \.offset) { _, ligne in
                    LigneFiche(libelle: ligne.0, valeur: ligne.1)
                }
                if proprietaire != FormatsDuSite.tiret {
                    Divider()
                    CoordonneesView(
                        titre: "\(TextesAcces.proprietaire) \(proprietaire)", email: bail.bailleurEmail,
                        telephone: bail.bailleurTelephone)
                }
            }
        }
    }
}
