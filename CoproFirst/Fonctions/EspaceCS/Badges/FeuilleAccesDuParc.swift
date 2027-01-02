// SPDX-FileCopyrightText: 2027 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce que le parc ouvre en feuille : un accès à enregistrer, ou celui qu'on corrige.
enum FeuilleDuParc: Identifiable {
    case nouvel
    case correction(AccesDuParc)

    var acces: AccesDuParc? {
        switch self {
        case .nouvel: nil
        case .correction(let acces): acces
        }
    }
    var id: String { acces?.id ?? "nouvel" }  // langue : interne
    /// Court : « Enregistrer un accès », le nom du bouton, se coupait entre « Annuler » et « Enregistrer ».
    var titre: String { acces == nil ? TextesAcces.nouvelAcces : TextesSaisieAcces.corrigerTitre }
}

/// « Enregistrer un accès » et « Corriger l'accès » (`FormulaireAcces.svelte`, #943). Rien ne se saisit avant que
/// tout soit lu : une liste qui manque ferait partir un corps faux (`PropositionsAcces`).
struct FeuilleAccesDuParc: View {
    let feuille: FeuilleDuParc
    let installation: Installation
    /// La session : ce que la feuille propose se lit chez six services.
    let service: any ServiceCoproFirst
    let parc: any ServiceBadgesCS
    let avis: AvisDuGeste
    /// La clé du porteur devenu, à relire et à montrer.
    let enregistre: (String) -> Void
    @State private var propositions: PropositionsAcces?
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        if let propositions {
            FormulaireAcces(
                feuille: feuille, installation: installation, service: parc, avis: avis, propositions: propositions,
                enregistre: enregistre)
        } else {
            FeuilleDeSaisie(titre: feuille.titre, erreur: erreur, reessayer: { Task { await lire() } }, contenu: {
                if erreur == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .accessibilityLabel("Chargement")
                }
            }, barre: {
                ToolbarItem(placement: .cancellationAction) { Button(TextesFeuille.annuler) { fermer() } }
            })
            .task { await lire() }
        }
    }

    private func lire() async {
        erreur = nil
        do {
            let lues = try await service.propositionsDAcces(installation)
            propositions = feuille.acces.map(lues.avec) ?? lues
        } catch is CancellationError {
        } catch {
            erreur = ErreurService.depuis(error).phrase
        }
    }
}

/// Le formulaire, une fois tout lu : sa saisie naît ici de l'accès servi et des baux.
private struct FormulaireAcces: View {
    let feuille: FeuilleDuParc
    let installation: Installation
    let service: any ServiceBadgesCS
    let avis: AvisDuGeste
    let propositions: PropositionsAcces
    let enregistre: (String) -> Void
    private let depart: SaisieAcces
    @State private var saisie: SaisieAcces
    @State private var proposees: [PorteProposee] = []
    @State private var envoi = false
    @State private var erreur: String?
    @State private var abandon = false
    @Environment(\.dismiss) private var fermer

    init(
        feuille: FeuilleDuParc, installation: Installation, service: any ServiceBadgesCS, avis: AvisDuGeste,
        propositions: PropositionsAcces, enregistre: @escaping (String) -> Void
    ) {
        self.feuille = feuille
        self.installation = installation
        self.service = service
        self.avis = avis
        self.propositions = propositions
        self.enregistre = enregistre
        depart = feuille.acces.map { SaisieAcces($0, baux: propositions.baux) } ?? SaisieAcces()
        _saisie = State(initialValue: depart)
    }

    private var entamee: Bool { saisie != depart }

    var body: some View {
        FeuilleDeSaisie(titre: feuille.titre, erreur: erreur) {
            SectionsDeLObjet(saisie: $saisie)
            SectionPortes(saisie: $saisie, propositions: propositions, proposees: proposees)
            SectionTextesAcces(saisie: $saisie)
            SectionDossier(saisie: $saisie)
            SectionsDuDetenteur(saisie: $saisie, propositions: propositions)
        } barre: {
            BoutonsFeuille(
                envoi: envoi, actif: !saisie.incomplete, identifiant: "cs.acces.enregistrer",
                annuler: { if entamee { abandon = true } else { fermer() } }, envoyer: envoyer)
        }
        .disabled(envoi)
        .interactiveDismissDisabled(entamee || envoi)
        .confirmationDialog(TextesSaisieAcces.abandonTitre, isPresented: $abandon, titleVisibility: .visible) {
            Button(TextesSaisieAcces.abandonner, role: .destructive) { fermer() }
                .accessibilityIdentifier("cs.acces.abandonner")
            Button(TextesSaisieAcces.continuer, role: .cancel) {}
        }
        .task(id: demande) { await proposer() }
    }

    /// De qui et de quoi la proposition se déduit ; `nil` : il n'y a rien à proposer.
    private var demande: DemandeDePortes? {
        guard propositions.suitLeLot(saisie.type) else { return nil }
        return switch saisie.detenteur {
        case .lot: DemandeDePortes(porteur: saisie.porteur, lot: saisie.lot)
        case .personne: DemandeDePortes(porteur: nil, lot: saisie.lot)
        case .prestataire, .stock: nil
        }
    }

    /// Celles du lot d'avant ne se reprennent pas pour celui-ci. Une proposition qui ne vient pas n'arrête aucun
    /// geste : elle est la SEULE lecture dont l'échec se tait.
    private func proposer() async {
        proposees = []
        guard let demande, let lues = try? await service.portesProposees(demande, dans: installation),
            !Task.isCancelled
        else { return }
        withAnimation(.snappy) { proposees = lues }
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            let porteur = try await service.enregistrer(saisie, numero: feuille.acces?.numero, dans: installation)
            avis.direApresFermeture(TextesSaisieAcces.enregistre)
            enregistre(porteur)
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
