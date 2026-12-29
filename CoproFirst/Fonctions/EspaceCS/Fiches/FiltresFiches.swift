// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import SwiftUI

/// Les filtres de la recherche, en deux rangées comme sur le site : « Où », aux valeurs que le serveur
/// propose, et « Situation ». Un filtre retenu prend la couleur de la résidence et dit sa valeur.
struct FiltresFiches: View {
    @Binding var criteres: CriteresFiches
    let proposes: FichesTrouvees

    var body: some View {
        rangee(TextesFiches.ou) {
            MenuDeFiltre(
                libelle: TextesFiches.filtrerBatiment, tous: TextesFiches.tousBatiments,
                options: servies(proposes.batiments), valeur: $criteres.batiment, code: "batiment")
            MenuDeFiltre(
                libelle: TextesFiches.filtrerEtage, tous: TextesFiches.tousEtages,
                options: servies(proposes.etages), valeur: $criteres.etage, code: "etage")
            MenuDeFiltre(
                libelle: TextesFiches.filtrerNature, tous: TextesFiches.toutesNatures,
                options: servies(proposes.natures), valeur: $criteres.nature, code: "nature")
        }
        rangee(TextesFiches.situation) {
            MenuDeFiltre(
                libelle: TextesFiches.filtrerLien, tous: TextesFiches.tousLiens,
                options: Components.Schemas.TypeLien.allCases.map { ($0, Self.libelle($0)) },
                valeur: $criteres.lien, code: "lien")
            MenuDeFiltre(
                libelle: TextesFiches.filtrerBail, tous: TextesFiches.bailOuNon,
                options: [(true, TextesFiches.avecBail), (false, TextesFiches.sansBail)],
                valeur: $criteres.bail, code: "bail")
            MenuDeFiltre(
                libelle: TextesFiches.filtrerBadge, tous: TextesFiches.badgeOuNon,
                options: [(true, TextesFiches.avecBadge), (false, TextesFiches.sansBadge)],
                valeur: $criteres.badge, code: "badge")
            MenuDeFiltre(
                libelle: TextesFiches.filtrerAVerifier, tous: TextesFiches.verifierOuNon,
                options: [(true, TextesFiches.verifierSeulement)],
                valeur: Binding { criteres.aVerifier ? true : nil } set: { criteres.aVerifier = $0 ?? false },
                code: "averifier")
        }
    }

    private func rangee(_ titre: String, @ViewBuilder _ menus: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titre).styleLibelle()
            ScrollView(.horizontal) {
                HStack(spacing: 8) { menus() }.padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .jusquAuxBords(Mise.marge)
        }
    }

    private func servies(_ choix: [ChoixDeFiltre]) -> [(String, String)] { choix.map { ($0.valeur, $0.libelle) } }

    /// Le lien au lot, aux mots du site : sa table `TYPES_LIEN`, générée (`typesLien`, #771).
    static func libelle(_ lien: Components.Schemas.TypeLien) -> String {
        TablesEspaceCS.liens[lien.rawValue] ?? ReplisServis.valeur
    }
}

/// Un filtre en menu (`PastilleDeroulante.svelte`) : « tous » par défaut, sinon la valeur retenue, à
/// l'allure d'une `Pastille`.
private struct MenuDeFiltre<Valeur: Hashable>: View {
    /// Ce que filtre le menu, lu par VoiceOver (« Filtrer par bâtiment »).
    let libelle: String
    let tous: String
    let options: [(Valeur, String)]
    @Binding var valeur: Valeur?
    let code: String

    var body: some View {
        Menu {
            Picker(libelle, selection: $valeur) {
                Text(tous).tag(Valeur?.none)
                ForEach(options, id: \.0) { option in Text(option.1).tag(Optional(option.0)) }
            }
        } label: {
            Label(retenu, systemImage: "chevron.down")
                .labelStyle(TitreAvantIcone(policeIcone: .caption2.weight(.semibold)))
                .habitDePastille(retenue: valeur != nil)
        }
        .accessibilityLabel(libelle)
        .accessibilityValue(retenu)
        .accessibilityIdentifier("fiches.filtre.\(code)")
    }

    private var retenu: String {
        guard let valeur else { return tous }
        return options.first { $0.0 == valeur }?.1 ?? ReplisServis.valeur
    }
}
