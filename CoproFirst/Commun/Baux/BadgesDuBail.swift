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
    /// Monte à chaque relecture demandée : un historique des badges resté ouvert se relit, même d'une résidence qui
    /// ne sert pas les badges sous les baux.
    private(set) var version = 0
    /// Un geste est en route : les autres attendent son retour et la relecture.
    fileprivate(set) var envoi = false
    @ObservationIgnored private var rang = 0

    func relire(_ service: (any ServiceAccesDuBail)?, vusPar lecteur: LecteurDuBail, dans installation: Installation)
        async {
        version += 1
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

    /// Aucun badge parti : il a bougé depuis la lecture, le geste n'a rien fait.
    func issue(_ code: String, partis: Int) -> PhraseAvis {
        switch self {
        case .remettre: TextesAccesDuBail.remis(partis, reussite: TextesAccesDuBail.remis(code))
        case .rendre: TextesAcces.recuperes(partis, reussite: TextesAccesDuBail.rendu(code))
        }
    }

    func sOffre(_ acces: AccesDuBail, bail: BailDesBadges) -> Bool {
        self == .remettre ? bail.remet(acces) : bail.rend(acces)
    }
}

/// Les badges des baux d'UN écran, et ce que celui qui le tient en fait (#756, #770) : sous chaque bail en cours,
/// remettre ou rendre un badge, « 🪄 Auto », et la feuille « 🔑 Accès ». Les gestes, leur avis et la relecture sont
/// écrits ici une fois, pour le bailleur et pour le conseil : ils ne diffèrent que par `lecteur`.
@MainActor
struct BadgesSousLesBaux {
    let badges: BadgesDesBaux
    let lecteur: LecteurDuBail
    let installation: Installation
    let service: any ServiceAccesDuBail
    private let avis: AvisDuGeste
    let ouvrir: (Bail) -> Void

    /// `nil` sous la porte : aucune de ces routes ne part.
    init?(
        _ service: Any?, badges: BadgesDesBaux, tenusPar lecteur: LecteurDuBail, dans installation: Installation,
        avis: AvisDuGeste, ouvrir: @escaping (Bail) -> Void
    ) {
        guard installation.sert(.accesDuBail), let service = service as? any ServiceAccesDuBail else { return nil }
        self.badges = badges
        self.lecteur = lecteur
        self.installation = installation
        self.service = service
        self.avis = avis
        self.ouvrir = ouvrir
    }

    func relire() async { await badges.relire(service, vusPar: lecteur, dans: installation) }

    /// Un seul badge, remis ou rendu.
    func deplacer(_ acces: AccesDuBail, _ geste: GesteDeBadge, bail: Bail) async {
        await agir {
            let seul = BadgesDesignes([acces])
            let partis =
                switch geste {
                case .remettre: try await service.remettre(seul, bail: bail.id, par: lecteur, dans: installation)
                case .rendre: try await service.rendre(seul, bail: bail.id, par: lecteur, dans: installation)
                }
            return geste.issue(acces.code, partis: partis.count)
        }
    }

    /// « 🪄 Auto » (`affecterAuto` du site) : les badges que la feuille retient d'office, remis d'un toucher.
    func affecterLesRecommandes(_ bail: Bail) async {
        await agir {
            let liste = try await service.acces(bail: bail.id, vuPar: lecteur, dans: installation)
            let choix = ChoixDesAcces(bail: BailDesBadges(bail, dans: installation), lectureSeule: false, liste: liste)
            guard !choix.aTransferer.isEmpty else {
                return PhraseAvis(texte: TextesAccesDuBail.rienAAffecter, ton: .info)
            }
            let partis = try await service.remettre(
                BadgesDesignes(choix.aTransferer), bail: bail.id, par: lecteur, dans: installation)
            return TextesAccesDuBail.affectes(partis.count)
        }
    }

    private func agir(_ geste: () async throws -> PhraseAvis) async {
        guard !badges.envoi else { return }
        badges.envoi = true
        defer { badges.envoi = false }
        await avis.annoncer(geste)
        await relire()
    }
}

/// « 🔑 Accès », et « 🪄 Auto » à qui en décide : les gestes des badges parmi ceux d'un bail en cours.
struct BoutonsDesBadges: View {
    let bail: Bail
    let sous: BadgesSousLesBaux

    var body: some View {
        Button { sous.ouvrir(bail) } label: { LibelleDeGeste(titre: TextesAccesDuBail.acces) }
            .accessibilityIdentifier("bail.acces.\(bail.id)")
        if sous.lecteur.decide(bail) {
            Button { Task { await sous.affecterLesRecommandes(bail) } } label: {
                LibelleDeGeste(titre: TextesAccesDuBail.auto)
            }
            .disabled(sous.badges.envoi)
            .gesteEnLigne()
            .accessibilityHint(TextesAccesDuBail.autoAide)
            .accessibilityIdentifier("bail.auto.\(bail.id)")
        }
    }
}

/// Le titre d'un geste écrit en texte dans une carte de bail : une cible entière, qui passe à la ligne.
struct LibelleDeGeste: View {
    let titre: String

    var body: some View {
        Text(titre).multilineTextAlignment(.leading).frame(minHeight: Mise.cible)
    }
}

/// « Vigik et télécommandes » d'un bail, sous son lot (`BadgesDuBail.svelte`, #756) : où est chaque badge, et le
/// geste qui le déplace. Le choix parmi tous les lots et l'historique restent à la feuille des accès.
struct BadgesDuBail: View {
    let bail: Bail
    let sous: BadgesSousLesBaux
    @Environment(\.palette) private var palette

    var body: some View {
        if sous.badges.etat == .illisibles {
            Text(TextesAccesDuBail.illisibles)
                .font(.subheadline)
                .foregroundStyle(palette.warningTexte)
                .accessibilityIdentifier("bail.badges.illisibles.\(bail.id)")
        } else if let acces = sous.badges.etat.acces(bail.id) {
            LignesDeBadges(bail: bail.id, acces: acces, vide: TextesAccesDuBail.aucun) { badge in
                if sous.lecteur.decide(bail) { gestes(badge) }
            }
        }
    }

    private func gestes(_ acces: AccesDuBail) -> some View {
        let cible = BailDesBadges(bail, dans: sous.installation)
        return ForEach(GesteDeBadge.allCases.filter { $0.sOffre(acces, bail: cible) }, id: \.self) { geste in
            Button { Task { await sous.deplacer(acces, geste, bail: bail) } } label: {
                LibelleDeGeste(titre: geste.libelle)
            }
            .font(.subheadline.weight(.semibold))
            .disabled(sous.badges.envoi)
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
