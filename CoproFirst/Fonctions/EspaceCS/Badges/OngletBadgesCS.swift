// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Badges & télécommandes » (onglet `badges`, `BadgesCopropriete.svelte`) : qui
/// détient quoi. La recherche en tête (code, porteur, lot), le type dessous, puis une ligne
/// par porteur, qui se déplie (#929) — la question qu'on pose à cette liste est « que détient
/// cette personne ».
///
/// Consultation seule dans l'app : enregistrer, corriger, exporter et retirer un accès
/// se font sur le site (la note de `Parite/PARITE.md` le dit).
struct OngletBadgesCS: OngletDePage {
    let contexte: ContexteOnglet
    @State private var parc: [AccesDuParc]?
    @State private var erreur: String?
    @State private var pli = PliDuParc()
    @Environment(\.palette) private var palette
    @Environment(\.defilementDePage) private var defilement
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if let service = contexte.serviceBadges {
            contenu(service)
                .task(id: contexte.actualisation) { await charger(service) }
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }

    @ViewBuilder
    private func contenu(_ service: any ServiceBadgesCS) -> some View {
        if let parc {
            VStack(alignment: .leading, spacing: 16) {
                EcartsDuParc(
                    service: service, installation: contexte.installation, actualisation: contexte.actualisation)
                liste(parc)
            }
        } else if let erreur {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesBadgesCS.erreurTitre).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: erreur) { Task { await charger(service) } }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { rang in
                    CarteDePorteur(
                        groupe: GroupeDuParc.par([TextesBadgesCS.exempleSquelette])[0],
                        pli: Pliage(
                            ouvert: false, precision: TextesBadgesCS.acces(1),
                            identifiant: "cs.badges.squelette.\(rang)") {})
                }
            }
            .redacted(reason: .placeholder)
            .accessibilityLabel("Chargement")
        }
    }

    @ViewBuilder
    private func liste(_ parc: [AccesDuParc]) -> some View {
        if parc.isEmpty {
            ContentUnavailableView(
                TextesBadgesCS.videTitre, systemImage: "key.slash", description: Text(TextesBadgesCS.videMessage))
        } else {
            let groupes = pli.groupes(parc)
            let ouvert = pli.ouvert(groupes)
            VStack(alignment: .leading, spacing: 12) {
                ChampRecherche(
                    texte: $pli.recherche, indication: TextesBadgesCS.recherche, identifiant: "cs.badges.recherche")
                FiltreTypes(type: $pli.type)
                if groupes.isEmpty {
                    Text(TextesBadgesCS.aucunResultat).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                LazyVStack(spacing: 10) {
                    ForEach(groupes) { carte($0, ouverte: ouvert == $0.nom, parmi: groupes) }
                }
                Text(TextesBadgesCS.compte(groupes.reduce(0) { $0 + $1.acces.count }, sur: parc.count))
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("cs.badges.compte")
            }
            .animation(.snappy(duration: 0.2), value: groupes)
        }
    }

    private func carte(_ groupe: GroupeDuParc, ouverte: Bool, parmi groupes: [GroupeDuParc]) -> some View {
        let identifiant = "cs.badges.porteur.\(groupe.acces[0].id)"
        return CarteDePorteur(
            groupe: groupe,
            pli: Pliage(
                ouvert: ouverte, precision: TextesBadgesCS.acces(groupe.acces.count), identifiant: identifiant
            ) {
                Pliage.basculer(versLe: ouverte ? nil : identifiant, dans: defilement, anime: !mouvementReduit) {
                    pli.basculer(groupe, parmi: groupes)
                }
            })
    }

    private func charger(_ service: any ServiceBadgesCS) async {
        do {
            parc = try await service.parc(contexte.installation)
            erreur = nil
        } catch {
            if parc == nil { erreur = ErreurService.phrase(error, sinon: TextesBadgesCS.erreurTitre) }
        }
    }
}

/// Le filtre « Type » : Tous, puis les familles du site (`TYPES_ACCES`, généré).
private struct FiltreTypes: View {
    @Binding var type: TypeAcces?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(TextesBadgesCS.type).styleLibelle()
            RangeeDePastilles(retenue: type, debord: Mise.marge) {
                HStack(spacing: 8) {
                    Pastille(libelle: TextesBadgesCS.tous, retenue: type == nil) { type = nil }
                        .repereDePastille(nil as TypeAcces?)
                    ForEach(TypeAcces.allCases) { option in
                        Pastille(libelle: option.libelle, retenue: type == option) {
                            withAnimation(.snappy(duration: 0.2)) { type = type == option ? nil : option }
                        }
                        .accessibilityIdentifier("cs.badges.type.\(option.rawValue)")
                        .repereDePastille(option as TypeAcces?)
                    }
                }
                .padding(.vertical, 2)
            }
            .sensoryFeedback(.selection, trigger: type)
        }
    }
}
