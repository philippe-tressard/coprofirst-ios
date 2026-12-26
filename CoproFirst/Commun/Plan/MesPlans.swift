// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les étages des lots du compte, lus une fois pour l'écran. `nil` dans l'environnement : la résidence ne sert
/// pas le plan, ou il se lit encore — rien ne s'affiche.
struct MesEtages {
    var etages: [EtagePlan] = []
    /// Non vide : ils n'ont pas pu se lire.
    var erreur: String?
}

extension EnvironmentValues {
    @Entry var mesEtages: MesEtages?
}

extension View {
    /// Lit `GET /plan/mes-niveaux` derrière sa porte, et le donne aux vues qui situent un lot. `version` change
    /// quand la page se relit.
    func avecMesEtages(_ service: Any, _ installation: Installation, version: Int = 0) -> some View {
        modifier(LectureDeMesEtages(service: service as? any ServicePlan, installation: installation, version: version))
    }
}

private struct LectureDeMesEtages: ViewModifier {
    let service: (any ServicePlan)?
    let installation: Installation
    let version: Int
    @State private var lus: MesEtages?

    func body(content: Content) -> some View {
        content
            .environment(\.mesEtages, lus)
            .task(id: version) {
                guard installation.sert(.mesNiveaux), let service else { return }
                do {
                    lus = MesEtages(etages: try await service.mesNiveaux(installation))
                } catch is CancellationError {
                    return
                } catch {
                    // Une relecture qui échoue ne retire pas les plans déjà lus.
                    guard lus?.etages.isEmpty ?? true else { return }
                    lus = MesEtages(erreur: ErreurService.depuis(error).phrase)
                }
            }
    }
}

/// « Où se trouve mon lot », sous un lot de « Mes lots » (`PlanDuLot.svelte`). Un duplex est dessiné sur deux
/// étages : les deux se montrent. Un lot que personne n'a dessiné n'affiche rien.
struct PlanDuLot: View {
    let lot: Int?
    @Environment(\.mesEtages) private var mesEtages
    @Environment(\.palette) private var palette

    var body: some View {
        if let mesEtages, let lot {
            if let erreur = mesEtages.erreur {
                Text(TextesPlan.echec(erreur)).font(.subheadline).foregroundStyle(palette.textMuted)
            } else {
                let vues = mesEtages.etages.filter { $0.lots.contains(lot) }.flatMap { $0.vues(pour: [lot]) }
                ForEach(vues, id: \.cle) { etage in
                    PlanSitue(titre: TextesPlan.ouSeTrouve, etage: etage, allumes: [lot], approcher: true)
                        .id("\(lot)-\(etage.cle)")
                }
            }
        }
    }
}

/// « Mes lots » d'un bailleur (`LotsBailleur.svelte`) : un seul plan sous ses lots, celui du lot choisi parmi ceux
/// qui sont dessinés.
struct PlanDesLotsSitues: View {
    let lots: [(id: Int, nom: String)]
    @Environment(\.mesEtages) private var mesEtages
    @State private var choisi: Int?

    var body: some View {
        if let mesEtages {
            let dessines = Set(mesEtages.etages.flatMap(\.lots))
            let situes = lots.filter { dessines.contains($0.id) }
            let retenu = situes.first { $0.id == choisi } ?? situes.first
            if retenu != nil || mesEtages.erreur != nil {
                Carte {
                    VStack(alignment: .leading, spacing: 12) {
                        if situes.count > 1 {
                            FlowCapsules {
                                ForEach(situes, id: \.id) { lot in
                                    Pastille(libelle: lot.nom, retenue: lot.id == retenu?.id) { choisi = lot.id }
                                        .accessibilityIdentifier("plan.lot.\(lot.id)")
                                }
                            }
                        }
                        PlanDuLot(lot: retenu?.id ?? lots.first?.id)
                    }
                }
            }
        }
    }
}

/// Les plans des lots d'une personne sur « Ma fiche » (`PlansDesLots.svelte`, côté « soi ») : les lots que personne
/// n'a dessinés sont nommés AVANT les plans, puis un plan par étage où elle a un lot.
struct PlansDesLots: View {
    let lots: [(id: Int, nom: String)]
    @Environment(\.mesEtages) private var mesEtages
    @Environment(\.palette) private var palette

    var body: some View {
        if let mesEtages, !lots.isEmpty {
            if let erreur = mesEtages.erreur {
                Text(TextesPlan.echec(erreur)).font(.subheadline).foregroundStyle(palette.textMuted)
            } else {
                plans(mesEtages.etages)
            }
        }
    }

    @ViewBuilder private func plans(_ etages: [EtagePlan]) -> some View {
        let ids = Set(lots.map(\.id))
        let dessines = Set(etages.flatMap(\.lots))
        let absents = lots.filter { !dessines.contains($0.id) }
        if !absents.isEmpty {
            Text(TextesPlan.pasDessines(absents.count) + " " + absents.map(\.nom).joined(separator: ", "))
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("plan.pasDessines")
        }
        ForEach(etages.flatMap { $0.vues(pour: ids) }, id: \.cle) { etage in
            let situes = lots.filter { etage.lots.contains($0.id) }
            if !situes.isEmpty {
                PlanSitue(
                    titre: situes.map(\.nom).joined(separator: ", "), etage: etage, allumes: Set(situes.map(\.id)))
            }
        }
    }
}

extension EtagePlan {
    /// Un étage, ou la portion d'un bâtiment dans un sous-sol commun.
    var cle: String { "\(id)-\(batimentId ?? 0)" }
}
