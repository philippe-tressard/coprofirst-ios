// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Mes lots & accès » (page `mon-lot` du site, #13) : quatre onglets — Mes lots,
/// Mes badges d’accès (Vigik), Télécommandes de parking, Gestion locative (à qui la
/// gère). Les deux gestes d'accès sont en haut, sur les deux onglets d'accès.
struct AccesView: View {
    /// Les descriptifs du site, relus (`DescriptifsRelus`) dans la langue appliquée (#540).
    static var descriptifs: [String: String] {
        DescriptifsRelus.affiches(TablesAcces.descriptifs, page: "mon-lot")
    }
    let contexte: ContexteDeMenu
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var etat = EtatAcces()
    @State private var onglet = "lots"
    @State private var feuille: FeuilleAcces?
    @State private var versionAcces = 0

    init(contexte: ContexteDeMenu) { self.contexte = contexte }

    var body: some View {
        Group {
            if let service = parcours.serviceAcces {
                page(service)
            } else {
                Bientot(page: contexte.page, installation: contexte.installation)
            }
        }
        .navigationTitle(contexte.page.titre)
        .titreDeMenu()
    }

    private func page(_ service: any ServiceAcces) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BarreOnglets(onglets: etat.onglets, actif: $onglet)
                // Ceux qui promettent un geste laissé au site ne s'affichent pas (`DescriptifsRelus`, #402).
                if let descriptif = Self.descriptifs[onglet] {
                    Text(TexteDuSite.apercu(descriptif)).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                contenu(service)
            }
            .padding(.horizontal, Mise.marge)
            .padding(.bottom, 32)
            .largeurDeLecture()
        }
        .background(palette.bg)
        .actualisable { await charger(service) }
        .toolbar {
            PastilleOuSuisJe(installation: contexte.installation, cloche: true)
            if onglet == "badges" || onglet == "telecommandes" {
                ToolbarItem(placement: .topBarLeading) { menuGestes }
            }
            if onglet == "location", gereLesArrivants {
                ToolbarItem(placement: .topBarLeading) { boutonArrivant }
            }
        }
        .sheet(item: $feuille, onDismiss: { etat.avis.feuilleFermee() }, content: { quoi in
            feuilleDe(quoi, service: service)
                .feuilleACrans()
        })
        .avisEphemere(etat.avis)
        .task { await charger(service) }
        .onChange(of: etat.onglets.map(\.id)) { _, ids in
            // Un onglet masqué ne s'atteint pas (la redirection du site).
            if !ids.contains(onglet) { onglet = "lots" }
        }
    }

    @ViewBuilder
    private func contenu(_ service: any ServiceAcces) -> some View {
        switch etat.phase {
        case .chargement:
            SqueletteLots().redacted(reason: .placeholder).accessibilityLabel("Chargement")
        case .erreur(let phrase) where onglet == "lots" || onglet == "location":
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesAcces.erreurLots).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: phrase) { Task { await charger(service) } }
            }
        default:
            switch onglet {
            case "badges", "telecommandes":
                OngletAccesDetenus(
                    type: onglet == "badges" ? .vigik : .telecommande, installation: contexte.installation,
                    service: service, etat: etat, version: versionAcces)
            case "location":
                OngletLocation(
                    etat: etat,
                    gestes: gereLesArrivants
                        ? GestesDeBail(corriger: { feuille = .corriger($0) }, terminer: { feuille = .terminer($0) })
                        : nil)
            default:
                OngletLots(etat: etat)
            }
        }
    }

    /// « + » : les deux gestes, qui ne disent pas la même chose.
    private var menuGestes: some View {
        Menu {
            if etat.droits.peutDemander(lots: etat.lots) {
                Button { feuille = .demander } label: { Label(TextesAcces.nouvelAcces, systemImage: "plus.circle") }
                    .accessibilityIdentifier("acces.geste.demander")
            }
            Button { feuille = .declarer } label: {
                Label(TextesAcces.declarerUnAcces, systemImage: "checkmark.seal")
            }
            .accessibilityIdentifier("acces.geste.declarer")
        } label: {
            Image(systemName: "plus").font(.body.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
        .tint(palette.primaryPlein)
        .accessibilityLabel("Nouvel accès ou déclaration")
        .accessibilityIdentifier("acces.gestes")
    }

    /// Le conseil enregistre, corrige et termine les baux — ceux sans bailleur compris — dans une résidence
    /// qui sert le contrat 3.19.0 (#723). Le serveur reste le juge (`require_cs_or_admin`).
    private var gereLesArrivants: Bool {
        etat.droits.conseil && contexte.installation.sert(.arrivants) && parcours.serviceArrivants != nil
    }

    private var boutonArrivant: some View {
        Button { feuille = .arrivant } label: { Image(systemName: "plus").font(.body.weight(.semibold)) }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .tint(palette.primaryPlein)
            .accessibilityLabel(TextesArrivants.nouvelArrivant)
            .accessibilityIdentifier("acces.arrivant.nouveau")
    }

    @ViewBuilder
    private func feuilleDe(_ quoi: FeuilleAcces, service: any ServiceAcces) -> some View {
        switch quoi {
        case .demander:
            DemanderAccesView(lots: etat.lots, installation: contexte.installation, service: service) {
                etat.avis.direApresFermeture($0)
            }
        case .declarer:
            DeclarerAccesView(installation: contexte.installation, service: service) {
                etat.avis.direApresFermeture($0)
                versionAcces += 1
            }
        case .arrivant, .corriger, .terminer:
            if let arrivants = parcours.serviceArrivants { feuilleDuBail(quoi, arrivants, service: service) }
        }
    }

    /// Les trois feuilles des baux : chacune relit les baux une fois le geste fait (le serveur a terminé
    /// ceux que l'arrivant remplace, rendu les accès du bail terminé).
    @ViewBuilder
    private func feuilleDuBail(_ quoi: FeuilleAcces, _ arrivants: any ServiceArrivants, service: any ServiceAcces)
        -> some View {
        let installation = contexte.installation
        let fait: (String) -> Void = { phrase in
            etat.avis.direApresFermeture(phrase)
            Task { await etat.relireBaux(installation, avec: service) }
        }
        switch quoi {
        case .corriger(let bail):
            CorrigerBailView(bail: bail, installation: installation, service: arrivants, fait: fait)
        case .terminer(let bail):
            TerminerBailView(bail: bail, installation: installation, service: arrivants, fait: fait)
        default:
            NouvelArrivantView(installation: installation, service: arrivants, baux: etat.bauxActifs, fait: fait)
        }
    }

    private func charger(_ service: any ServiceAcces) async {
        await parcours.rafraichirProfil()
        let droits = DroitsAcces(parcours.ouverteAJour?.profil)
        await etat.charger(contexte.installation, avec: service, droits: droits)
    }
}

extension AccesView: EcranDeMenu {}

private struct SqueletteLots: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Carte {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Caractéristiques").font(.title3)
                    ForEach(0..<5, id: \.self) { _ in
                        LigneFiche(
                            libelle: "Libellé",  // langue : squelette masqué (redacted), jamais lu
                            valeur: "Une valeur")  // langue : squelette masqué (redacted), jamais lu
                    }
                }
            }
        }
    }
}
