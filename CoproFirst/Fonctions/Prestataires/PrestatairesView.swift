// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Prestataires » (page `prestataires` du site, #13) : trois onglets — Prestataires,
/// Contrats, Consommations. Le conseil syndical y note, corrige et retire les avis (#207).
struct PrestatairesView: View {
    /// Les descriptifs du site, relus (`DescriptifsRelus`) dans la langue appliquée (#540).
    static var descriptifs: [String: String] {
        DescriptifsRelus.affiches(TablesPrestataires.descriptifs, page: "prestataires")
    }
    let contexte: ContexteDeMenu
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var onglet = "prestataires"
    @State private var avis = AvisDuGeste()

    init(contexte: ContexteDeMenu) { self.contexte = contexte }

    var body: some View {
        Group {
            if let service = parcours.servicePrestataires {
                page(service)
            } else {
                Bientot(page: contexte.page, installation: contexte.installation)
            }
        }
        .navigationTitle(contexte.page.titre)
        .titreDeMenu()
        .pageVue(CheminDuSite.onglet(onglet, de: contexte.page.route))
    }

    private func page(_ service: any ServicePrestataires) -> some View {
        let installation = contexte.installation
        let droits = DroitsAcces(parcours.ouverteAJour?.profil)
        let conseil = droits.conseil
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BarreOnglets(
                    onglets: OngletsDuSite.ouverts(page: "prestataires", droits: droits.onglet), actif: $onglet)
                if let descriptif = Self.descriptifs[onglet] {
                    Text(TexteDuSite.apercu(descriptif)).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                Chargement(
                    charger: { try await DonneesPrestataires.lire(installation, service: service) },
                    contenu: { donnees, recharger in
                        let gestes = GestesAvis(conseil: conseil, avis: avis, apres: recharger)
                        switch onglet {
                        case "contrats":
                            OngletContrats(
                                donnees: donnees, installation: installation, service: service, gestes: gestes)
                        case "consommations":
                            OngletConsommations(
                                donnees: donnees, installation: installation, service: service, conseil: conseil)
                        default:
                            OngletPrestataires(
                                donnees: donnees, installation: installation, service: service, gestes: gestes)
                        }
                    },
                    squelette: { SquelettePrestataires() }
                )
                if conseil {
                    Text(TextesPrestataires.gestesSurLeSite)
                        .font(.footnote)
                        .foregroundStyle(palette.textMuted)
                }
            }
            .padding(.horizontal, Mise.marge)
            .padding(.bottom, 32)
            .largeurDeLecture()
        }
        .background(palette.bg)
        .avisEphemere(avis)
        .toolbar { PastilleOuSuisJe(installation: installation, cloche: true) }
    }
}

extension PrestatairesView: EcranDeMenu {}

/// Ce que les trois onglets partagent, chargé une fois : les fiches, les contrats en
/// cours, les équipements (libellés et ordre, servis par l'API). Les avis d'un prestataire
/// se lisent quand sa fiche s'ouvre (`RecapitulatifAvis`).
struct DonneesPrestataires: Sendable {
    let prestataires: [Prestataire]
    let contrats: [Contrat]
    let equipements: [Equipement]
    /// Les contrats groupés par équipement, rangés une fois à la réception, jamais dans le
    /// corps d'une vue (#608).
    let groupesDeContrats: [GroupeDeContrats]

    init(prestataires: [Prestataire], contrats: [Contrat], equipements: [Equipement]) {
        self.prestataires = prestataires
        self.contrats = contrats
        self.equipements = equipements
        groupesDeContrats = GroupeDeContrats.ranges(contrats, equipements: equipements)
    }

    static func lire(
        _ installation: Installation, service: any ServicePrestataires
    ) async throws -> DonneesPrestataires {
        async let prestataires = service.prestataires(installation, archives: false)
        async let contrats = service.contrats(installation, archives: false)
        async let equipements = service.equipements(installation)
        // Les équipements ne bloquent pas : sans eux, l'écran reste lisible.
        return try await DonneesPrestataires(
            prestataires: prestataires, contrats: contrats, equipements: (try? await equipements) ?? [])
    }

    /// `equipLabel` : le libellé servi, ou le code brut s'il est inconnu.
    func equipement(_ code: String) -> String { equipements.first { $0.code == code }?.libelle ?? code }

    func contrats(de prestataire: Prestataire) -> [Contrat] { contrats.filter { $0.prestataireId == prestataire.id } }
}

private struct SquelettePrestataires: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<4, id: \.self) { _ in
                Carte {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Un prestataire de la résidence").font(.headline)
                        Text("Maintenance\(Separateur.point)Ascenseurs").font(.subheadline)
                    }
                }
            }
        }
    }
}
