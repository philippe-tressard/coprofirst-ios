// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI

/// Les badges de tous les baux en cours, lus en UNE fois (`badgesDesBaux` du site, #756) : la dernière lecture
/// demandée l'emporte, et un échec ne se rend jamais comme « aucun badge ».
@MainActor
@Observable
final class BadgesDesBaux {
    enum Etat: Equatable {
        /// Pas encore lus, ou d'une résidence qui ne les sert pas (sous le contrat 3.41.0) : rien ne s'affiche.
        case nonLus
        case illisibles
        case lus([Int: [AccesDuBail]])

        /// Ce que la dernière lecture dit de CE bail ; absent d'elle (enregistré depuis), `nil` : pas encore lu,
        /// jamais « aucun badge ».
        func acces(_ bail: Int) -> [AccesDuBail]? {
            if case .lus(let parBail) = self { parBail[bail] } else { nil }
        }
    }

    private(set) var etat = Etat.nonLus
    @ObservationIgnored private var rang = 0

    func relire(_ service: (any ServiceAccesDuBail)?, vusPar lecteur: LecteurDuBail, dans installation: Installation)
        async {
        guard installation.sert(.badgesDesBaux), let service else { return }
        rang += 1
        let mien = rang
        do {
            let lus = try await service.badgesDesBaux(vusPar: lecteur, dans: installation)
            if mien == rang { etat = .lus(lus) }
        } catch {
            if mien == rang, !Task.isCancelled { etat = .illisibles }
        }
    }
}

/// Le geste qui déplace un badge, ses mots, et le badge à qui il s'offre.
enum GesteDeBadge: String, CaseIterable, Sendable {
    case remettre, rendre

    var libelle: String { self == .remettre ? TextesAccesDuBail.remettre : TextesAccesDuBail.rendre }

    func annonce(_ code: String) -> String {
        self == .remettre ? TextesAccesDuBail.remettre(code) : TextesAccesDuBail.rendre(code)
    }

    func reussite(_ code: String) -> String {
        self == .remettre ? TextesAccesDuBail.remis(code) : TextesAccesDuBail.rendu(code)
    }

    func sOffre(_ acces: AccesDuBail, bail: BailDesBadges) -> Bool {
        self == .remettre ? bail.remet(acces) : bail.rend(acces)
    }
}

extension ServiceAccesDuBail {
    /// Un seul badge, remis ou rendu. Aucun revenu : il a bougé depuis la lecture, le geste n'a rien fait.
    func deplacer(_ acces: AccesDuBail, _ geste: GesteDeBadge, bail: Int, dans installation: Installation)
        async throws {
        let seul = BadgesDesignes([acces])
        switch geste {
        case .remettre: try await remettre(seul, bail: bail, dans: installation)
        case .rendre:
            guard try await !rendre(seul, bail: bail, dans: installation).isEmpty else {
                throw ErreurService.refus(.init(phrase: TextesAcces.aucunARecuperer))
            }
        }
    }
}

/// Ce que la liste des baux montre des badges sous chaque bail en cours.
struct BadgesSousLesBaux {
    let badges: BadgesDesBaux
    let installation: Installation
    /// Déplacer un badge : le conseil, tant qu'aucun copropriétaire n'est inscrit sur le lot
    /// (`acces_par_le_conseil`, servi) ; `nil` : lecture seule.
    var deplacer: (@MainActor (GesteDeBadge, AccesDuBail, Bail) async -> Void)?
}

/// « Vigik et télécommandes » d'un bail, sous son lot (`BadgesDuBail.svelte`, #756) : où est chaque badge, et le
/// geste qui le déplace. Le choix parmi tous les lots et l'historique restent à la feuille des accès.
struct BadgesDuBail: View {
    let bail: Bail
    let sous: BadgesSousLesBaux
    @State private var envoi = false
    @Environment(\.palette) private var palette

    var body: some View {
        if sous.badges.etat == .illisibles {
            Text(TextesAccesDuBail.illisibles)
                .font(.subheadline)
                .foregroundStyle(palette.warningTexte)
                .accessibilityIdentifier("bail.badges.illisibles.\(bail.id)")
        } else if let acces = sous.badges.etat.acces(bail.id) {
            LignesDeBadges(bail: bail.id, acces: acces, vide: TextesAccesDuBail.aucun) { badge in
                if let deplacer = sous.deplacer, bail.accesParLeConseil { gestes(badge, deplacer) }
            }
        }
    }

    @ViewBuilder
    private func gestes(
        _ acces: AccesDuBail, _ deplacer: @escaping @MainActor (GesteDeBadge, AccesDuBail, Bail) async -> Void
    ) -> some View {
        let cible = BailDesBadges(bail, dans: sous.installation)
        ForEach(GesteDeBadge.allCases.filter { $0.sOffre(acces, bail: cible) }, id: \.self) { geste in
            Button {
                envoi = true
                Task {
                    await deplacer(geste, acces, bail)
                    envoi = false
                }
            } label: {
                Text(geste.libelle).multilineTextAlignment(.leading).frame(minHeight: Mise.cible)
            }
            .font(.subheadline.weight(.semibold))
            .disabled(envoi)
            .gesteEnLigne()
            .accessibilityLabel(geste.annonce(acces.code))
            .accessibilityIdentifier("bail.badge.\(bail.id).\(acces.id).\(geste.rawValue)")
        }
    }
}

/// Les badges d'un bail, en lignes ; `geste` : ce qui se fait de chacun, rien pour qui lit seulement.
struct LignesDeBadges<Geste: View>: View {
    let bail: Int
    let acces: [AccesDuBail]
    /// Ce que dit la liste vide : celle du lot, ou celle du locataire.
    let vide: String
    @ViewBuilder let geste: (AccesDuBail) -> Geste
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(TextesAccesDuBail.badges)
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier("bail.badges.\(bail)")
            if acces.isEmpty {
                Text(vide).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            ForEach(acces) { badge in
                Divider()
                ligne(badge)
            }
        }
    }

    private func ligne(_ acces: AccesDuBail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                FlowCapsules {
                    Text(LibellesAcces.typeAcces(acces.type)).font(.subheadline).foregroundStyle(palette.text)
                    Text(acces.code).font(.subheadline.monospaced()).foregroundStyle(palette.text)
                    PastilleDuDetenteur(acces: acces)
                    if acces.statut != "actif" {
                        let statut = LibellesAcces.statutAcces(acces.statut)
                        PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                    }
                }
                if acces.statut == "actif", let motif = acces.motif {
                    Text(motif).font(.caption).foregroundStyle(palette.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            geste(acces)
        }
    }
}

/// « Chez locataire » ou « Chez bailleur » : où est un badge d'un bail, sous le bail et dans la feuille des accès.
struct PastilleDuDetenteur: View {
    let acces: AccesDuBail

    var body: some View {
        PastilleTeinte(
            libelle: acces.chezLocataire ? TextesAccesDuBail.chezLocataire : TextesAccesDuBail.chezBailleur,
            badge: acces.chezLocataire ? "badge-yellow" : "badge-blue", compacte: true)
    }
}
