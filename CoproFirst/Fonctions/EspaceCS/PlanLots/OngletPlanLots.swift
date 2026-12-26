// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Espace CS › Plan des lots (`OngletPlanLots.svelte`, #747) : où se trouve chaque lot, sur le plan des
/// niveaux dessinés ou sur la coupe ; une case ou un lot touché mène à sa fiche.
struct OngletPlanLots: OngletDePage {
    let contexte: ContexteOnglet
    @State private var choisie: FicheAOuvrir?

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if !contexte.installation.sert(.planDuConseil) {
            OngletPlusTard(
                titre: TextesPlanLots.plusTardTitre, texte: TextesPlanLots.plusTard, identifiant: "planLots.plusTard",
                installation: contexte.installation)
        } else if let service = contexte.service as? any ServicePlanLots, let fiches = contexte.serviceFiches {
            ListeEtFiche(selection: $choisie, memoire: "plan-lots") {
                PlanLotsDuConseil(
                    service: service, installation: contexte.installation, actualisation: contexte.actualisation)
            } fiche: { cible in
                SuiteDeFiches(
                    depart: cible, source: SourceDesFiches(service: fiches, installation: contexte.installation))
            }
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }
}

private enum VueDuPlan { case plan, coupe }

private struct PlanLotsDuConseil: View {
    let service: any ServicePlanLots
    let installation: Installation
    let actualisation: Int
    @State private var lu: PlanCharge?
    @State private var erreur: String?
    @State private var essai = 0
    @State private var recherche = ""
    @State private var vue = VueDuPlan.plan
    @Environment(\.palette) private var palette

    private struct PlanCharge {
        var schema: SchemaDeCoupe
        var niveaux: [NiveauResume]
        var residence: PlanDeResidence?
    }

    private struct Demande: Hashable {
        let actualisation: Int
        let essai: Int
    }

    private var demande: Demande { Demande(actualisation: actualisation, essai: essai) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let erreur {
                VStack(alignment: .leading, spacing: 4) {
                    Text(TextesPlanLots.impossible).font(.headline).foregroundStyle(palette.text)
                    MessageErreur(texte: erreur) { essai += 1 }
                }
            } else if let lu {
                contenu(lu)
            } else {
                ProgressView().frame(maxWidth: .infinity).accessibilityIdentifier("planLots.chargement")
            }
        }
        .task(id: demande) { await lire() }
    }

    @ViewBuilder private func contenu(_ lu: PlanCharge) -> some View {
        let trouves = lu.schema.trouves(recherche)
        let allumes = Set(trouves.map(\.id))
        let affichee = lu.niveaux.isEmpty ? VueDuPlan.coupe : vue
        if lu.niveaux.isEmpty, let residence = lu.residence {
            DessinDeResidence(plan: residence)
        }
        if !lu.niveaux.isEmpty {
            Picker(TextesPlanLots.vue, selection: $vue) {
                Text(TextesPlanLots.plan).tag(VueDuPlan.plan)
                Text(TextesPlanLots.coupe).tag(VueDuPlan.coupe)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("planLots.vue")
        }
        ChampRecherche(texte: $recherche, indication: TextesPlanLots.indication, identifiant: "planLots.recherche")
        if !recherche.trimmingCharacters(in: .whitespaces).isEmpty {
            compte(trouves, dessines: Set(lu.niveaux.flatMap(\.lots)), affichee: affichee)
        }
        if lu.schema.cases.isEmpty {
            ContentUnavailableView(TextesPlanLots.aucunLot, systemImage: "building.2")
        } else if affichee == .plan {
            PlanDesNiveaux(
                service: service, installation: installation, niveaux: NiveauxDuPlan(niveaux: lu.niveaux),
                residence: lu.residence, allumes: allumes, actualisation: actualisation)
        } else {
            CoupeDesLots(schema: lu.schema, allumes: allumes)
        }
    }

    private func compte(_ trouves: [CaseDeLot], dessines: Set<Int>, affichee: VueDuPlan) -> some View {
        let horsPlan = affichee == .plan ? trouves.filter { !dessines.contains($0.id) }.count : 0
        var phrase = TextesPlanLots.trouves(trouves.count)
        if horsPlan > 0 { phrase += " " + TextesPlanLots.horsPlan(horsPlan) }
        return Text(phrase)
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .accessibilityIdentifier("planLots.compte")
    }

    private func lire() async {
        do {
            async let schema = service.schemaEnCoupe(installation)
            async let niveaux = service.niveauxDuPlan(installation)
            let (coupe, dessines) = try await (schema, niveaux)
            // Le contour ne fait qu'accompagner : sans lui, le plan et la coupe restent lisibles.
            let residence = try? await service.planDeResidence(installation)
            try Task.checkCancellation()
            lu = PlanCharge(schema: coupe, niveaux: dessines, residence: residence)
            erreur = nil
        } catch is CancellationError {
            return
        } catch {
            // Une relecture qui échoue ne retire pas ce qui est déjà lu.
            if lu == nil { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
