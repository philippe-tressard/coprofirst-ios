// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les niveaux dessinés (`PlanNiveaux.svelte`) : un bâtiment, un étage, le dessin ; « Résidence » montre le
/// contour des bâtiments.
struct PlanDesNiveaux: View {
    let service: any ServicePlanLots
    let installation: Installation
    let niveaux: NiveauxDuPlan
    let residence: PlanDeResidence?
    let allumes: Set<Int>
    /// Ceux qui mènent d'un niveau à l'autre (`aSuivre`).
    let suivis: Set<Int>
    /// Le lot désigné depuis sa fiche : son niveau s'ouvre d'assez près pour qu'on le lise.
    let vise: LotVise?
    let actualisation: Int
    @State private var choix: NiveauxDuPlan.Choix?
    @State private var lus: [Int: EtagePlan] = [:]
    @State private var erreur: String?
    @State private var essai = 0
    @Environment(\.palette) private var palette

    private struct Demande: Hashable {
        let niveau: Int?
        let actualisation: Int
        let essai: Int
    }

    private var demande: Demande { Demande(niveau: choix?.niveau, actualisation: actualisation, essai: essai) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let choix {
                choisir(choix)
                if choix.residence, let residence {
                    DessinDeResidence(plan: residence)
                } else if let etage = lus[choix.niveau] {
                    PlanSitue(titre: nil, etage: etage, allumes: allumes, marquerLeTouche: true, vise: vise) {
                        fiches($0)
                    }
                    .id(etage.id)
                } else if let erreur {
                    MessageErreur(texte: erreur) { essai += 1 }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
        }
        // Au retour d'une fiche, le niveau choisi reste : on ne suit qu'une recherche ou une liste qui change.
        .onAppear { if choix == nil { choix = niveaux.suivre(suivis, depuis: nil) } }
        .onChange(of: suivis) { _, ids in choix = niveaux.suivre(ids, depuis: choix) }
        // Le même lot désigné de nouveau ne change pas `suivis` : son niveau se rouvre quand même.
        .onChange(of: vise) { choix = niveaux.suivre(suivis, depuis: choix) }
        .onChange(of: niveaux.niveaux.map(\.id)) { choix = niveaux.suivre(suivis, depuis: choix) }
        .task(id: demande) { await lire() }
    }

    @ViewBuilder private func choisir(_ choix: NiveauxDuPlan.Choix) -> some View {
        FlowCapsules {
            ForEach(niveaux.batiments, id: \.self) { nom in
                Pastille(libelle: nom, retenue: !choix.residence && choix.batiment == nom) {
                    self.choix = niveaux.changer(pour: nom, depuis: choix)
                }
                .accessibilityIdentifier("planLots.batiment.\(nom)")
            }
            if residence != nil {
                Pastille(libelle: TextesPlanLots.residence, retenue: choix.residence) { self.choix?.residence = true }
                    .accessibilityIdentifier("planLots.residence")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(TextesPlanLots.batiment)
        if !choix.residence {
            FlowCapsules {
                ForEach(niveaux.etages(de: choix.batiment)) { niveau in
                    Pastille(libelle: niveau.libelle, retenue: niveau.id == choix.niveau) {
                        self.choix = niveaux.ouvrir(niveau, depuis: choix)
                    }
                    .accessibilityIdentifier("planLots.etage.\(niveau.id)")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(TextesPlanLots.etage)
        }
    }

    /// Les fiches des lots de la forme touchée, ou comment les ouvrir.
    @ViewBuilder private func fiches(_ lots: [LotDeZoneDuPlan]) -> some View {
        if lots.isEmpty {
            Text(TextesPlanLots.toucher).font(.footnote).foregroundStyle(palette.textMuted)
        } else {
            ForEach(lots) { lot in
                LienDeFiche(valeur: FicheAOuvrir.lot(lot.id)) {
                    Label(TextesPlanLots.fiche(lot.nom), systemImage: "person.text.rectangle")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: Mise.cible)
                }
                .tint(palette.primary)
                .elementIdentifie("planLots.fiche.\(lot.id)", lu: TextesPlanLots.fiche(lot.nom))
            }
        }
    }

    private func lire() async {
        erreur = nil
        guard let id = choix?.niveau else { return }
        do {
            let etage = try await service.niveauDuPlan(id, dans: installation)
            lus[id] = etage
        } catch is CancellationError {
            return
        } catch {
            if lus[id] == nil, !Task.isCancelled { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
