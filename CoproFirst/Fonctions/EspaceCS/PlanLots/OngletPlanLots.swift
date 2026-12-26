// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Espace CS › Plan des lots (`OngletPlanLots.svelte`, #747) : où se trouve chaque lot, sur le plan des
/// niveaux dessinés ou sur la coupe ; une case ou un lot touché mène à sa fiche.
struct OngletPlanLots: OngletDePage {
    let contexte: ContexteOnglet
    @State private var choisie: FicheAOuvrir?
    @Environment(Parcours.self) private var parcours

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
                    depart: cible,
                    source: SourceDesFiches(service: fiches, installation: contexte.installation)
                        .menantAuPlan($choisie, par: parcours))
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
    /// Le lot désigné depuis sa fiche : allumé avec ceux que la recherche trouve (`?lot=` du site).
    @State private var designe: Int?
    @Environment(Parcours.self) private var parcours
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
        .onChange(of: parcours.porte.lotDuPlan, initial: true) { _, lot in
            guard let lot else { return }
            designe = lot
            recherche = ""
            parcours.porte.lotDuPlan = nil
            montrerLeDesigne()
        }
    }

    /// Le plan s'il dessine le lot désigné, la coupe sinon (`vueDe` du site).
    private func montrerLeDesigne() {
        guard let designe, let lu else { return }
        vue = lu.niveaux.contains { $0.lots.contains(designe) } ? .plan : .coupe
    }

    @ViewBuilder private func contenu(_ lu: PlanCharge) -> some View {
        let trouves = lu.schema.trouves(recherche)
        let cherches = Set(trouves.map(\.id))
        let allumes = cherches.union([designe].compactMap { $0 })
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
                residence: lu.residence, allumes: allumes,
                suivis: NiveauxDuPlan.aSuivre(trouves: cherches, designe: designe), actualisation: actualisation)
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
            let residence: PlanDeResidence?
            do { residence = try await service.planDeResidence(installation) } catch { residence = lu?.residence }
            try Task.checkCancellation()
            let premiere = lu == nil
            lu = PlanCharge(schema: coupe, niveaux: dessines, residence: residence)
            if premiere { montrerLeDesigne() }
            erreur = nil
        } catch is CancellationError {
            return
        } catch {
            // Une relecture qui échoue ne retire pas ce qui est déjà lu.
            if lu == nil, !Task.isCancelled { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
