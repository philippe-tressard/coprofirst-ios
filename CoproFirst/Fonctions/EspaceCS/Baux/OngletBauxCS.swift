// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Espace CS › Baux** (`OngletBauxConseil.svelte`, #744, coprofirst#3918) : tous les baux de la
/// résidence, et l'arrivant que le conseil enregistre. Né de Mes lots & accès, où le conseil les
/// tenait parmi ses propres lots — l'écran d'une personne, pour un travail de la copropriété.
///
/// La liste est celle de Mes lots (`ListeDesBaux`), avec les gestes du conseil : enregistrer un
/// arrivant, corriger un bail, le terminer (#723) — derrière la porte `.arrivants` —, accueillir une personne
/// (#760, porte `.bienvenue`), relire ce qui s'est fait d'un bail (#767, porte `.historiqueDuBail`). Au-dessous, tous
/// les baux en lecture, ce que Mon lot montrait au conseil d'une telle résidence.
struct OngletBauxCS: OngletDePage {
    let contexte: ContexteOnglet
    @State private var lu: LectureBauxCS?
    @State private var erreur: String?
    @State private var feuille: FeuilleBail?
    @State private var badges = BadgesDesBaux()
    @Environment(\.palette) private var palette

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        contenu
            .task(id: contexte.actualisation) { await charger() }
            .toolbar {
                if arrivants != nil, lu?.gestes == true {
                    ToolbarItem(placement: .topBarLeading) { boutonArrivant }
                }
            }
            .sheet(item: $feuille, onDismiss: feuilleFermee, content: { quoi in
                if let arrivants { feuilleDe(quoi, arrivants).feuilleACrans(pleine: quoi.pleine) }
            })
    }

    private var arrivants: (any ServiceArrivants)? { contexte.service as? any ServiceArrivants }

    /// Les badges d'un bail (#754), derrière leur porte (contrat 3.36.0).
    private var accesDuBail: (any ServiceAccesDuBail)? {
        contexte.installation.sert(.accesDuBail) ? contexte.service as? any ServiceAccesDuBail : nil
    }

    @ViewBuilder private var contenu: some View {
        if let lu {
            ListeDesBaux(
                baux: lu.baux, lots: lu.lots,
                gestes: lu.gestes
                    ? GestesDeBail(
                        corriger: { feuille = .corriger($0) },
                        acces: accesDuBail == nil ? nil : { feuille = .acces($0) },
                        terminer: { feuille = .terminer($0) },
                        accueillir: contexte.installation.sert(.bienvenue) ? { feuille = .bienvenue($0) } : nil)
                    : nil,
                historique: HistoriquesDesBaux(contexte.service, vusPar: .conseil, dans: contexte.installation)
                    .map(HistoriqueSousLeBail.duBail),
                badges: BadgesSousLesBaux(
                    badges: badges, installation: contexte.installation, deplacer: lu.gestes ? deplacer : nil))
        } else if let erreur {
            MessageErreur(texte: erreur) { Task { await charger() } }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
                .accessibilityLabel(Text("Chargement"))
        }
    }

    /// Les badges se lisent sous la liste et se déplacent dans la feuille : elle fermée, ils se relisent.
    private func feuilleFermee() {
        contexte.avis.feuilleFermee()
        Task { await relireLesBadges() }
    }

    private func deplacer(_ geste: GesteDeBadge, _ acces: AccesDuBail, _ bail: Bail) async {
        await contexte.avis.agir(avec: accesDuBail, reussite: geste.reussite(acces.code)) {
            try await $0.deplacer(acces, geste, bail: bail.id, dans: contexte.installation)
        }
        await relireLesBadges()
    }

    private func relireLesBadges() async {
        guard lu?.baux.enCours.isEmpty == false else { return }
        await badges.relire(accesDuBail, vusPar: .conseil, dans: contexte.installation)
    }

    private var boutonArrivant: some View {
        Button { feuille = .arrivant } label: { Image(systemName: "plus").font(.body.weight(.semibold)) }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .tint(palette.primaryPlein)
            .accessibilityLabel(TextesArrivants.nouvelArrivant)
            .accessibilityIdentifier("baux.arrivant.nouveau")
    }

    /// Les feuilles des baux : celles qui changent un bail relisent les baux une fois le geste fait (le
    /// serveur a terminé ceux que l'arrivant remplace, rendu les accès du bail terminé).
    @ViewBuilder
    private func feuilleDe(_ quoi: FeuilleBail, _ arrivants: any ServiceArrivants) -> some View {
        let installation = contexte.installation
        let dire: (PhraseAvis) -> Void = { phrase in
            contexte.avis.direApresFermeture(phrase)
            Task { await charger() }
        }
        let fait: (String) -> Void = { dire(PhraseAvis(texte: $0)) }
        switch quoi {
        case .corriger(let bail):
            CorrigerBailView(
                bail: bail, baux: lu?.baux ?? [], installation: installation, service: arrivants, fait: fait)
        case .acces(let bail):
            if let accesDuBail {
                AccesDuBailView(bail: bail, installation: installation, service: accesDuBail)
            }
        case .terminer(let bail):
            TerminerBailView(bail: bail, installation: installation, service: arrivants, fait: fait)
        case .bienvenue(let bail):
            BienvenueView(bail: bail, installation: installation, service: arrivants, fait: dire)
        case .arrivant:
            NouvelArrivantView(
                installation: installation, service: arrivants, baux: lu?.baux.enCours ?? [], fait: dire)
        }
    }

    /// Un échec garde la liste d'avant : la phrase ne remplace l'écran que s'il n'avait rien.
    private func charger() async {
        do {
            lu = try await LectureBauxCS.lire(contexte.installation, avec: contexte.service)
            erreur = nil
            await relireLesBadges()
        } catch {
            if lu == nil { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Ce que l'onglet lit, et s'il offre les gestes du conseil.
struct LectureBauxCS: Sendable {
    let baux: [Bail]
    let lots: [LotDuCompte]
    let gestes: Bool

    /// Au contrat 3.19.0 (`.arrivants`), la route du conseil — ceux sans bailleur compris — et les
    /// lots de la résidence, qui nomment celui de chaque bail ; les gestes avec. Au-dessous, tous les
    /// baux par la route du plancher, en lecture. Le serveur reste le juge (`require_cs_or_admin`).
    static func lire(_ installation: Installation, avec service: any ServiceCoproFirst) async throws
        -> LectureBauxCS {
        if installation.sert(.arrivants), let arrivants = service as? any ServiceArrivants {
            async let lots = arrivants.tousLesLots(installation)
            let baux = try await arrivants.bauxDuConseil(installation)
            return LectureBauxCS(baux: baux, lots: (try? await lots) ?? [], gestes: true)
        }
        guard let acces = service as? any ServiceAcces else { throw ErreurService.inattendue(501) }
        return LectureBauxCS(baux: try await acces.baux(installation, tous: true), lots: [], gestes: false)
    }
}

/// Les feuilles d'un bail que le conseil tient (#723, #754, #760).
enum FeuilleBail: Identifiable {
    case arrivant
    case corriger(Bail)
    case acces(Bail)
    case terminer(Bail)
    case bienvenue(Bail)

    /// Les badges et leur historique tiennent mal dans une mi-hauteur.
    var pleine: Bool {
        if case .acces = self { true } else { false }
    }

    var id: String {
        switch self {
        case .arrivant: "arrivant"
        case .corriger(let bail): "corriger-\(bail.id)"
        case .acces(let bail): "acces-\(bail.id)"
        case .terminer(let bail): "terminer-\(bail.id)"
        case .bienvenue(let bail): "bienvenue-\(bail.id)"
        }
    }
}
