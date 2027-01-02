// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Lot et porteur » : qui détient l'accès, puis ce que ce détenteur demande. Un seul détenteur à la fois : ce
/// qu'on avait saisi pour un autre reste, et ne part pas.
struct SectionsDuDetenteur: View {
    @Binding var saisie: SaisieAcces
    let propositions: PropositionsAcces

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesDetenteur.detenuPar).styleLibelle()
                FlowCapsules {
                    ForEach(saisie.detenteurs) { detenteur in
                        Pastille(
                            libelle: TextesDetenteur.nom(detenteur), retenue: saisie.detenteur == detenteur
                        ) {
                            withAnimation(.snappy(duration: 0.2)) { saisie.detenteur = detenteur }
                        }
                        .accessibilityIdentifier("cs.acces.detenteur.\(detenteur.rawValue)")
                    }
                }
                .sensoryFeedback(.selection, trigger: saisie.detenteur)
            }
            .padding(.vertical, 4)
        } header: {
            Text(TextesDetenteur.titre)
        } footer: {
            if saisie.detenteur == .stock { Text(TextesDetenteur.stockAide) }
        }
        switch saisie.detenteur {
        case .stock: EmptyView()
        case .prestataire: prestataire
        case .personne:
            lot
            ChampsPersonneExterieure(
                saisie: $saisie.personne, identifiant: "cs.acces.personne", aide: TextesPersonneExterieure.aide)
        case .lot:
            lot
            enMain
        }
    }

    private var prestataire: some View {
        Section {
            LigneAChoisir(
                titre: TextesDetenteur.prestataire,
                groupes: [
                    .init(
                        choix: propositions.detenteurs.prestataires.map {
                            .init(valeur: $0.id, nom: $0.nom, repere: "\($0.id)")
                        }),
                ],
                retenu: saisie.prestataire, aucun: TextesDetenteur.choisir, identifiant: "cs.acces.prestataire"
            ) { saisie.prestataire = $0 }
        } footer: {
            Text(TextesDetenteur.prestataireAide)
        }
    }

    private var lot: some View {
        Section {
            LigneAChoisir(
                titre: TextesDetenteur.lot,
                groupes: [
                    GroupeDeChoix<Int?>(choix: [.init(valeur: nil, nom: TextesDetenteur.aucunLot, repere: "aucun")]),
                    GroupeDeChoix<Int?>(
                        choix: propositions.lots(pour: saisie.type).map {
                            .init(valeur: $0.id, nom: $0.libelle, repere: "\($0.id)")
                        }),
                ],
                retenu: saisie.lot, aucun: TextesDetenteur.aucunLot, identifiant: "cs.acces.lot"
            ) { saisie.changer(lot: $0, baux: propositions.baux) }
        } footer: {
            Text(TextesDetenteur.lotAide)
        }
    }

    private var enMain: some View {
        Section {
            LigneAChoisir(
                titre: TextesDetenteur.enMain, groupes: quiLAEnMain, retenu: saisie.enMain,
                aucun: TextesDetenteur.personneDeConnu, identifiant: "cs.acces.en-main"
            ) { saisie.confier(a: $0, baux: propositions.baux) }
        } footer: {
            Text(TextesDetenteur.enMainAide)
        }
    }

    private var quiLAEnMain: [GroupeDeChoix<EnMain>] {
        let (locataires, comptes) = propositions.enMain(saisie)
        return [
            .init(choix: [.init(valeur: .personne, nom: TextesDetenteur.personneDeConnu, repere: "aucun")]),
            .init(titre: TextesDetenteur.locataires, choix: locataires),
            .init(titre: TextesDetenteur.comptes, choix: comptes),
        ].filter { !$0.choix.isEmpty }
    }
}

extension PropositionsAcces {
    /// Qui peut l'avoir en main : les locataires des baux, puis les comptes — sans ceux qui y sont déjà comme
    /// locataires, le même nom se lirait deux fois.
    func enMain(_ saisie: SaisieAcces) -> (locataires: [ChoixPossible<EnMain>], comptes: [ChoixPossible<EnMain>]) {
        let baux = saisie.locatairesProposes(baux)
        let inscrits = Set(baux.compactMap(\.locataireId))
        return (
            baux.map { bail in
                .init(
                    valeur: .bail(bail.id),
                    nom: [bail.nomLocataire, nomDuLot(bail.lotId)].compactMap { $0 }
                        .joined(separator: Separateur.tiret),
                    repere: "bail-\(bail.id)")
            },
            detenteurs.comptes.filter { !inscrits.contains($0.id) || saisie.porteur == $0.id }
                .map { .init(valeur: .compte($0.id), nom: $0.nom, repere: "compte-\($0.id)") })
    }
}

/// Une valeur à choisir, sous le nom qu'on lit.
struct ChoixPossible<Valeur: Hashable>: Hashable, Identifiable {
    let valeur: Valeur
    let nom: String
    /// Ce qui le désigne dans les essais : le nom affiché change avec la langue et ses espaces.
    let repere: String
    var id: Valeur { valeur }
}

struct GroupeDeChoix<Valeur: Hashable>: Hashable {
    var titre: String?
    let choix: [ChoixPossible<Valeur>]
}

/// La valeur retenue, et la page qui la choisit : une résidence a des centaines de lots et de comptes, qu'un menu
/// du système ne sait pas chercher.
private struct LigneAChoisir<Valeur: Hashable>: View {
    let titre: String
    let groupes: [GroupeDeChoix<Valeur>]
    let retenu: Valeur?
    /// Ce qui se lit tant que rien n'est retenu.
    let aucun: String
    let identifiant: String
    let choisir: (Valeur) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        let nom = groupes.flatMap(\.choix).first { $0.valeur == retenu }?.nom
        NavigationLink {
            PageDeChoix(titre: titre, groupes: groupes, retenu: retenu, identifiant: identifiant, choisir: choisir)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: titre).font(.footnote).foregroundStyle(palette.textMuted)
                Text(verbatim: nom ?? aucun).foregroundStyle(nom == nil ? palette.textMuted : palette.text)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(titre)
            .accessibilityValue(nom ?? aucun)
        }
        .accessibilityIdentifier(identifiant)
    }
}

/// La liste d'un choix, sa recherche en tête ; toucher une ligne la retient et revient à la feuille.
private struct PageDeChoix<Valeur: Hashable>: View {
    let titre: String
    let groupes: [GroupeDeChoix<Valeur>]
    let retenu: Valeur?
    let identifiant: String
    let choisir: (Valeur) -> Void
    @State private var recherche = ""
    @Environment(\.dismiss) private var revenir
    @Environment(\.palette) private var palette

    private var trouves: [GroupeDeChoix<Valeur>] {
        groupes.map { groupe in
            GroupeDeChoix(
                titre: groupe.titre,
                choix: groupe.choix.filter { Recherche.contientTousLesMots([$0.nom], recherche) })
        }
        .filter { !$0.choix.isEmpty }
    }

    var body: some View {
        List {
            Section {
                ChampRecherche(
                    texte: $recherche, indication: TextesDetenteur.aChercher, identifiant: "\(identifiant).recherche")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if trouves.isEmpty {
                ContentUnavailableView.search(text: recherche).listRowBackground(Color.clear)
            }
            ForEach(trouves, id: \.self) { groupe in
                Section {
                    ForEach(groupe.choix) { ligne($0) }
                } header: {
                    if let titre = groupe.titre { Text(verbatim: titre) }
                }
            }
        }
        .fondDeFormulaire()
        .navigationTitle(titre)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ligne(_ choix: ChoixPossible<Valeur>) -> some View {
        Button {
            choisir(choix.valeur)
            revenir()
        } label: {
            HStack {
                Text(verbatim: choix.nom).foregroundStyle(palette.text)
                Spacer(minLength: 8)
                if choix.valeur == retenu {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(palette.primary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(choix.valeur == retenu ? .isSelected : [])
        .accessibilityIdentifier("\(identifiant).choix.\(choix.repere)")
    }
}
