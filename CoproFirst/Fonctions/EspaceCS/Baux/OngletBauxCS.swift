// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// **Espace CS › Baux** (`OngletBauxConseil.svelte`, #744, coprofirst#3918) : tous les baux de la
/// résidence, et l'arrivant que le conseil enregistre. Né de Mes lots & accès, où le conseil les
/// tenait parmi ses propres lots — l'écran d'une personne, pour un travail de la copropriété.
///
/// La liste est celle de Mes lots (`ListeDesBaux`), avec les gestes du conseil : enregistrer un
/// arrivant, corriger un bail, le terminer (#723), accueillir une personne (#760), relire ce qui s'est
/// fait d'un bail (#767), et y laisser un commentaire (#820).
struct OngletBauxCS: OngletDePage {
    let contexte: ContexteOnglet
    @State private var lu: LectureBauxCS?
    @State private var erreur: String?
    @State private var feuille: FeuilleBail?
    @State private var badges = BadgesDesBaux()
    @State private var commentaires = EtatDesRetours()
    /// La recherche et la personne ouverte (#906) : la page les tient, un arrivant enregistré s'y montre.
    @State private var pli = PliDesBaux()
    @Environment(\.palette) private var palette
    @Environment(Parcours.self) private var parcours

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        contenu
            .task(id: contexte.actualisation) { await charger() }
            .toolbar {
                if arrivants != nil, lu != nil {
                    ToolbarItem(placement: .topBarLeading) { boutonArrivant }
                }
            }
            .sheet(item: $feuille, onDismiss: feuilleFermee, content: { quoi in
                if let arrivants { feuilleDe(quoi, arrivants).feuilleACrans(pleine: quoi.pleine) }
            })
            .gestesDeRetour(retours) { await charger() }
            .onChange(of: parcours.porte.bailAPreparer, initial: true) { preparer() }
            .onChange(of: lu == nil) { preparer() }
            // Baux illisibles, onglet quitté : le bail en attente ne s'ouvre pas plus tard, dans une autre résidence.
            .onDisappear { parcours.porte.bailAPreparer = nil }
    }

    /// Le bail préparé depuis une fiche (#837) s'ouvre une fois les baux lus : le formulaire dit celui qu'il
    /// remplace.
    private func preparer() {
        guard lu != nil, let bail = parcours.porte.bailAPreparer else { return }
        parcours.porte.bailAPreparer = nil
        feuille = .arrivant(bail)
    }

    private var arrivants: (any ServiceArrivants)? { contexte.service as? any ServiceArrivants }

    /// Les badges d'un bail et leurs gestes (#754).
    private var accesDesBaux: BadgesSousLesBaux? {
        BadgesSousLesBaux(
            contexte.service, badges: badges, tenusPar: .conseil, dans: contexte.installation, avis: contexte.avis
        ) { feuille = .acces($0) }
    }

    /// Commenter un bail, et les lots rendus sans bail aux Archives (#820).
    private var retours: RetoursDeLots? {
        RetoursDeLots(
            contexte.service, etat: commentaires, tenusPar: .conseil, dans: contexte.installation,
            avis: contexte.avis)
    }

    @ViewBuilder private var contenu: some View {
        if let lu {
            ListeDesBaux(
                sousOnglet: contexte.sousOnglet, pli: $pli, vuParLeConseil: true, baux: lu.baux, lots: lu.lots,
                gestes: GestesDeBail(
                    corriger: { feuille = .corriger($0) },
                    terminer: { feuille = .terminer($0) },
                    accueillir: { feuille = .bienvenue($0) }),
                historique: HistoriquesDesBaux(contexte.service, vusPar: .conseil, dans: contexte.installation),
                badges: accesDesBaux, retours: retours,
                annulation: AnnulationDeSortie(
                    contexte.service, vuPar: .conseil, dans: contexte.installation, avis: contexte.avis
                ) { await charger() },
                successifs: successifs(lu.baux))
        } else if let erreur {
            MessageErreur(texte: erreur) { Task { await charger() } }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
                .accessibilityLabel(Text("Chargement"))
        }
    }

    private func successifs(_ baux: [Bail]) -> LocatairesSuccessifs? {
        guard contexte.installation.sert(.secondsLocataires),
            let service = contexte.service as? any ServiceLocatairesDUnLot
        else { return nil }
        return LocatairesSuccessifs(service: service, installation: contexte.installation, version: baux.map(\.id))
    }

    /// Les badges se lisent sous la liste et se déplacent dans la feuille : elle fermée, ils se relisent.
    private func feuilleFermee() {
        contexte.avis.feuilleFermee()
        Task { await relireLesBadges() }
    }

    private func relireLesBadges() async {
        guard lu?.baux.enCours.isEmpty == false else { return }
        await accesDesBaux?.relire()
    }

    private var boutonArrivant: some View {
        Button { feuille = .arrivant(nil) } label: { Image(systemName: "plus").font(.body.weight(.semibold)) }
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
            if let accesDesBaux { AccesDuBailView(bail: bail, sous: accesDesBaux) }
        case .terminer(let bail):
            TerminerBailView(bail: bail, installation: installation, service: arrivants, fait: fait)
        case .bienvenue(let bail):
            BienvenueView(bail: bail, installation: installation, service: arrivants, fait: dire)
        case .arrivant(let prepare):
            NouvelArrivantView(
                installation: installation, service: arrivants, baux: lu?.baux.enCours ?? [], prepare: prepare
            ) { phrase, crees in
                // Sa section s'ouvre, aux Actifs, même si une recherche la cachait.
                if let premier = crees.first {
                    pli.montrer(premier)
                    contexte.sousOnglet.wrappedValue = nil
                }
                dire(phrase)
            }
        }
    }

    /// Un échec garde la liste d'avant : la phrase ne remplace l'écran que s'il n'avait rien.
    private func charger() async {
        commentaires.relireLesRendus()
        do {
            lu = try await LectureBauxCS.lire(contexte.installation, avec: contexte.service)
            erreur = nil
            await relireLesBadges()
        } catch {
            if lu == nil { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

/// Ce que l'onglet lit : la route du conseil — les baux sans bailleur compris — et les lots de la
/// résidence, qui nomment celui de chaque bail.
struct LectureBauxCS: Sendable {
    let baux: [Bail]
    let lots: [LotDuCompte]

    static func lire(_ installation: Installation, avec service: any ServiceCoproFirst) async throws
        -> LectureBauxCS {
        guard let arrivants = service as? any ServiceArrivants else { throw ErreurService.inattendue(501) }
        async let lots = arrivants.tousLesLots(installation)
        let baux = try await arrivants.bauxDuConseil(installation)
        return LectureBauxCS(baux: baux, lots: (try? await lots) ?? [])
    }
}

/// Les feuilles d'un bail que le conseil tient (#723, #754, #760).
enum FeuilleBail: Identifiable {
    /// Vide, ou préparé depuis la fiche d'un locataire (#837).
    case arrivant(BailAPreparer?)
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
