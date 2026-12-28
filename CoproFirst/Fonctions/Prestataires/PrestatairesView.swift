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
    @OngletTenu(page: "prestataires", defaut: "prestataires") private var ouvert
    @State private var avis = AvisDuGeste()

    init(contexte: ContexteDeMenu) { self.contexte = contexte }

    private var onglet: String { ouvert.onglet }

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
        .ongletDemande("prestataires") { ouvert = $0 }
        .pageVue(CheminDuSite.onglet(onglet, de: contexte.page.route))
    }

    private func page(_ service: any ServicePrestataires) -> some View {
        let installation = contexte.installation
        let droits = DroitsAcces(parcours.ouverteAJour?.profil)
        let conseil = droits.conseil
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BarreOnglets(
                    onglets: OngletsDuSite.ouverts(page: "prestataires", droits: droits.onglet), actif: $ouvert.choisi)
                if let descriptif = Self.descriptifs[onglet] {
                    Text(TexteDuSite.apercu(descriptif)).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                Chargement(
                    charger: { try await DonneesPrestataires.lire(installation, service: service) },
                    contenu: { donnees, recharger in
                        let gestes = GestesAvis(conseil: conseil, avis: avis, apres: recharger)
                        switch onglet {
                        case "contrats":
                            if let panne = donnees.contratsEnPanne {
                                ListeIllisible(erreur: panne, reessayer: recharger)
                            } else {
                                OngletContrats(
                                    donnees: donnees, installation: installation, service: service, gestes: gestes)
                            }
                        case "consommations":
                            OngletConsommations(
                                donnees: donnees, installation: installation, service: service, conseil: conseil)
                        default:
                            if let panne = donnees.prestatairesEnPanne {
                                ListeIllisible(erreur: panne, reessayer: recharger)
                            } else {
                                OngletPrestataires(
                                    donnees: donnees, installation: installation, service: service, gestes: gestes)
                            }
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
///
/// Une liste illisible n'éteint que son onglet (#726) : sa panne se garde dans
/// `prestatairesEnPanne` / `contratsEnPanne`, et les autres onglets restent servis.
struct DonneesPrestataires: Sendable {
    let prestataires: [Prestataire]
    let contrats: [Contrat]
    let equipements: [Equipement]
    /// Les contrats groupés par équipement, rangés une fois à la réception, jamais dans le
    /// corps d'une vue (#608).
    let groupesDeContrats: [GroupeDeContrats]
    /// La raison pour laquelle les fiches n'ont pas pu être lues (onglet Prestataires).
    let prestatairesEnPanne: ErreurService?
    /// La raison pour laquelle les contrats n'ont pas pu être lus (onglet Contrats).
    let contratsEnPanne: ErreurService?

    init(
        prestataires: [Prestataire], contrats: [Contrat], equipements: [Equipement],
        prestatairesEnPanne: ErreurService? = nil, contratsEnPanne: ErreurService? = nil
    ) {
        self.prestataires = prestataires
        self.contrats = contrats
        self.equipements = equipements
        self.prestatairesEnPanne = prestatairesEnPanne
        self.contratsEnPanne = contratsEnPanne
        groupesDeContrats = GroupeDeContrats.ranges(contrats, equipements: equipements)
    }

    /// Les trois lectures partent ensemble. Une liste illisible (réponse reçue mais qui ne
    /// se décode pas) ne vide que son onglet ; si les DEUX échouent pour une cause de
    /// transport (hors ligne, session expirée…), l'écran entier dit l'échec et se relit.
    static func lire(
        _ installation: Installation, service: any ServicePrestataires
    ) async throws -> DonneesPrestataires {
        async let prestataires = lecture { try await service.prestataires(installation, archives: false) }
        async let contrats = lecture { try await service.contrats(installation, archives: false) }
        async let equipements = service.equipements(installation)
        let (fiches, engagements) = await (prestataires, contrats)
        if case .failure(let erreur) = fiches, case .failure(let autre) = engagements,
            !erreur.estIllisible || !autre.estIllisible
        {
            throw erreur.estIllisible ? autre : erreur
        }
        // Les équipements ne bloquent pas : sans eux, l'écran reste lisible.
        return await DonneesPrestataires(
            prestataires: (try? fiches.get()) ?? [], contrats: (try? engagements.get()) ?? [],
            equipements: (try? equipements) ?? [],
            prestatairesEnPanne: fiches.erreur, contratsEnPanne: engagements.erreur)
    }

    private static func lecture<T: Sendable>(
        _ appel: @Sendable () async throws -> T
    ) async -> Result<T, ErreurService> {
        do { return .success(try await appel()) } catch { return .failure(ErreurService.depuis(error)) }
    }

    /// `equipLabel` : le libellé servi, ou le code brut s'il est inconnu.
    func equipement(_ code: String) -> String { equipements.first { $0.code == code }?.libelle ?? code }

    func contrats(de prestataire: Prestataire) -> [Contrat] { contrats.filter { $0.prestataireId == prestataire.id } }
}

/// L'onglet dont la liste n'a pas pu être lue : la phrase, et « Réessayer ». Les autres
/// onglets restent servis (#726).
private struct ListeIllisible: View {
    let erreur: ErreurService
    let reessayer: () -> Void

    var body: some View {
        MessageErreur(
            texte: erreur.estIllisible ? TextesPrestataires.listeIllisible : erreur.phrase, reessayer: reessayer)
    }
}

private extension Result {
    var erreur: Failure? { if case .failure(let erreur) = self { erreur } else { nil } }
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
