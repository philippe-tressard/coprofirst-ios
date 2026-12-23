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
        }
        .sheet(item: $feuille, onDismiss: { feuilleFermee(service) }, content: { quoi in
            feuilleDe(quoi, service: service)
                .feuilleACrans(pleine: quoi.pleine)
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
                VStack(alignment: .leading, spacing: 16) {
                    versLesBauxDeLaResidence
                    ListeDesBaux(
                        baux: etat.baux, lots: etat.lots, historique: historique, badges: accesDesBaux)
                }
            default:
                VStack(alignment: .leading, spacing: 16) {
                    versLesBauxDeLaResidence
                    OngletLots(etat: etat, installation: contexte.installation, service: service) {
                        await charger(service)
                    }
                }
            }
        }
    }

    /// Les badges de ses baux, que le bailleur remet et reprend (#770), derrière leur porte (contrat 3.36.0).
    private var accesDesBaux: BadgesSousLesBaux? {
        BadgesSousLesBaux(
            parcours.service, badges: etat.badges, tenusPar: .bailleur, dans: contexte.installation, avis: etat.avis
        ) { feuille = .acces($0) }
    }

    /// Les badges se lisent sous les baux et se déplacent dans la feuille : elle fermée, ils se relisent.
    private func feuilleFermee(_ service: any ServiceAcces) {
        etat.avis.feuilleFermee()
        guard onglet == "location" else { return }
        Task { await etat.relireLesBadges(contexte.installation, avec: service) }
    }

    /// Ce qui s'est fait sur un bail (#767) ; d'une résidence qui ne le sert pas, qui a remis ou repris ses badges
    /// (#754, coprofirst#3934), chacun derrière sa porte.
    private var historique: HistoriqueSousLeBail? {
        let installation = contexte.installation
        if let historiques = HistoriquesDesBaux(parcours.service, vusPar: .bailleur, dans: installation) {
            return .duBail(historiques)
        }
        guard installation.sert(.accesDuBail), let service = parcours.service as? any ServiceAccesDuBail
        else { return nil }
        return .desBadges { try await service.historique(bail: $0.id, vuPar: .bailleur, dans: installation) }
    }

    /// Les baux de la RÉSIDENCE vivent en Espace CS (#744, coprofirst#3918) : qui peut les lire y
    /// trouve le chemin d'ici, l'administrateur seul compris, qui n'a pas l'Espace CS dans sa barre.
    /// La porte l'ouvre sur l'onglet, ou, à lui, sur la page du site (#750).
    @ViewBuilder private var versLesBauxDeLaResidence: some View {
        if etat.droits.conseil {
            Button {
                let baux = OngletVise(page: "espace-cs", onglet: "baux")
                parcours.suivre(baux, auSite: TablesEspaceCS.routes[baux.onglet], dans: contexte.installation)
            } label: {
                Label(TextesAcces.tousLesBauxDeLaResidence, systemImage: "list.clipboard")
                    .frame(minHeight: Mise.cible, alignment: .leading)
            }
            .font(.subheadline.weight(.semibold))
            .tint(palette.primary)
            .accessibilityIdentifier("acces.versLesBaux")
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
        case .acces(let bail):
            if let accesDesBaux { AccesDuBailView(bail: bail, sous: accesDesBaux) }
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
