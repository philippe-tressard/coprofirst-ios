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
    @OngletTenu(page: "mon-lot", defaut: "lots") private var ouvert
    @State private var feuille: FeuilleAcces?
    @State private var versionAcces = 0
    @State private var versionFiche = 0
    /// La personne ouverte à « Gestion locative » (#906).
    @State private var pli = PliDesBaux()

    init(contexte: ContexteDeMenu) { self.contexte = contexte }

    private var onglet: String { ouvert.onglet }

    /// Un onglet masqué ne s'atteint pas (la redirection du site). « Gestion locative » dépend des
    /// baux : l'onglet demandé, ou gardé, ne se juge qu'une fois la page lue (#872).
    private var ongletMasque: Bool {
        etat.phase != .chargement && !etat.onglets.contains { $0.id == onglet }
    }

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
        .ongletDemande("mon-lot") { ouvert = $0 }
    }

    private func page(_ service: any ServiceAcces) -> some View {
        ScrollViewReader { defilement in
            defilable(service).environment(\.defilementDePage, defilement)
        }
    }

    private func defilable(_ service: any ServiceAcces) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BarreOnglets(onglets: etat.onglets, actif: $ouvert.choisi)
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
        .fondDePage()
        .avecMesEtages(service, contexte.installation, version: versionFiche)
        .actualisable {
            await charger(service)
            versionFiche += 1
        }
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
        .gestesDeRetour(retours) { await charger(service) }
        .avisEphemere(etat.avis)
        .task { await charger(service) }
        .onChange(of: ongletMasque) { _, masque in
            if masque { ouvert.choisi = "lots" }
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
            case "fiche":
                if let fiches = service as? any ServiceMaFiche {
                    OngletMaFiche(service: fiches, installation: contexte.installation).id(versionFiche)
                } else {
                    MessageErreur(texte: TextesAcces.ficheIndisponible)
                }
            case "location" where etat.droits.coproprietaire && !etat.bauxLus:
                if let echec = etat.echecDesBaux {
                    BauxIllisibles(phrase: echec) { await charger(service) }
                } else {
                    SqueletteLots().redacted(reason: .placeholder).accessibilityLabel("Chargement")
                }
            case "location":
                ListeDesBaux(
                    sousOnglet: $ouvert.sous, pli: $pli, baux: etat.baux, lots: etat.lots, historique: historique,
                    badges: accesDesBaux, retours: retours, annulation: AnnulationDeSortie(
                        parcours.service, vuPar: .bailleur, dans: contexte.installation, avis: etat.avis
                    ) { await charger(service) })
            default:
                OngletLots(etat: etat, installation: contexte.installation, service: service, retours: retours) {
                    await charger(service)
                }
            }
        }
    }

    /// Les badges de ses baux, que le bailleur remet et reprend (#770).
    private var accesDesBaux: BadgesSousLesBaux? {
        BadgesSousLesBaux(
            parcours.service, badges: etat.badges, tenusPar: .bailleur, dans: contexte.installation, avis: etat.avis
        ) { feuille = .acces($0) }
    }

    /// Ce que ce compte fait de ses lots loués (#820) : le locataire rend, le bailleur retire.
    private var retours: RetoursDeLots? {
        RetoursDeLots(
            parcours.service, etat: etat.retours, tenusPar: etat.droits.locataire ? .locataire : .bailleur,
            dans: contexte.installation, avis: etat.avis)
    }

    /// Les badges se lisent sous les baux et se déplacent dans la feuille : elle fermée, ils se relisent.
    private func feuilleFermee(_ service: any ServiceAcces) {
        etat.avis.feuilleFermee()
        guard onglet == "location" else { return }
        Task { await etat.relireLesBadges(contexte.installation, avec: service) }
    }

    /// Ce qui s'est fait sur un bail (#767), badges compris.
    private var historique: HistoriquesDesBaux? {
        HistoriquesDesBaux(parcours.service, vusPar: .bailleur, dans: contexte.installation)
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
                // « Mes demandes » la montre aussitôt, « Reçue » (#908).
                versionAcces += 1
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
        if droits.locataire || droits.bailleur { await retours?.relire() }
    }
}

extension AccesView: EcranDeMenu {}

struct SqueletteLots: View {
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
