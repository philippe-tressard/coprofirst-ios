// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation
import SwiftUI

/// Ce qu'un écran de baux sait des retours de lots (#820) : ce que le locataire peut rendre, les locataires que le
/// bailleur a sans bail, le geste ouvert, et ce qui doit se relire. La dernière lecture demandée l'emporte.
@MainActor
@Observable
final class EtatDesRetours {
    /// Ce que le serveur dit de chaque lot loué ; vide tant que rien n'est lu : aucun geste ne s'offre.
    fileprivate(set) var aRendre: [LotARendre] = []
    /// `nil` : pas lus — aucun lot ne se dit alors vacant.
    fileprivate(set) var sansBail: [LocataireSansBail]?
    /// La phrase de la lecture des locataires sans bail, tant que rien n'a été lu.
    fileprivate(set) var echecSansBail: String?
    /// Monte à chaque lot rendu ou retiré, et à chaque lecture de l'écran : les lots rendus se relisent.
    fileprivate(set) var version = 0
    /// Les commentaires laissés d'ici, par bail : son historique s'ouvre et se relit.
    fileprivate(set) var commentes: [Int: Int] = [:]
    /// Le geste dont la feuille est ouverte.
    var geste: GesteCommente?
    @ObservationIgnored fileprivate var rang = 0

    /// L'écran se relit : ce que l'autre partie a rendu ou retiré entre-temps aussi.
    func relireLesRendus() { version += 1 }
}

/// Les retours de lots d'UN écran, et ce que son lecteur en fait : écrits ici une fois pour le locataire, le bailleur
/// et le conseil, qui ne diffèrent que par `lecteur`.
@MainActor
struct RetoursDeLots {
    let etat: EtatDesRetours
    let lecteur: LecteurDesBaux
    let installation: Installation
    private let service: any ServiceRetourDeLot
    private let avis: AvisDuGeste

    /// `nil` d'un service qui ne sait pas rendre un lot.
    init?(
        _ service: Any?, etat: EtatDesRetours, tenusPar lecteur: LecteurDesBaux, dans installation: Installation,
        avis: AvisDuGeste
    ) {
        guard let service = service as? any ServiceRetourDeLot else { return nil }
        self.etat = etat
        self.lecteur = lecteur
        self.installation = installation
        self.service = service
        self.avis = avis
    }

    /// Ce que l'écran affiche à côté des baux. Un échec garde ce qui était lu, et se dit.
    func relire() async {
        etat.rang += 1
        let mien = etat.rang
        switch lecteur {
        case .conseil: return
        case .locataire:
            do {
                let lus = try await service.lotsARendre(installation)
                if mien == etat.rang { etat.aRendre = lus }
            } catch {
                guard mien == etat.rang, !Task.isCancelled else { return }
                avis.dire(ErreurService.phrase(error, sinon: TextesRetourDeLot.aRendreIllisibles), ton: .error)
            }
        case .bailleur:
            do {
                let lus = try await service.locatairesSansBail(installation)
                guard mien == etat.rang else { return }
                etat.sansBail = lus
                etat.echecSansBail = nil
            } catch {
                guard mien == etat.rang, !Task.isCancelled else { return }
                let phrase = ErreurService.phrase(error, sinon: TextesRetourDeLot.locatairesIllisibles)
                if etat.sansBail == nil { etat.echecSansBail = phrase } else { avis.dire(phrase, ton: .error) }
            }
        }
    }

    func peutRendre(_ lot: Int) -> Bool { etat.aRendre.contains { $0.lot == lot && $0.peutRendre } }

    /// Pourquoi ce lot ne se rend pas. Pour un seul lot loué, la question ne se pose pas : rien.
    func refus(_ lot: Int) -> String? {
        etat.aRendre.count > 1 ? etat.aRendre.first { $0.lot == lot }?.refus : nil
    }

    func rendus() async throws -> [LotRendu] {
        try await service.lotsRendus(vusPar: lecteur, dans: installation)
    }

    func ouvrir(_ geste: GesteCommente) { etat.geste = geste }

    /// Envoie le geste ; l'erreur remonte à la feuille, qui la dit et garde ce qui est écrit.
    func envoyer(_ saisie: SaisieDuGeste) async throws {
        switch saisie.geste {
        case .rendre(let lot, _):
            guard let motif = saisie.motif else { return }
            try await service.rendre(lot: lot, motif: motif, commentaire: saisie.envoye, dans: installation)
            etat.version += 1
        case .retirer(let locataire):
            try await service.retirer(locataire, commentaire: saisie.envoye, dans: installation)
            etat.version += 1
        case .commenter(let bail, _):
            guard let commentaire = saisie.envoye else { return }
            try await service.commenter(bail: bail, commentaire, par: lecteur, dans: installation)
            etat.commentes[bail, default: 0] += 1
        }
        avis.direApresFermeture(saisie.geste.reussite)
    }

    func feuilleFermee() { avis.feuilleFermee() }
}

/// « Rendre ce lot », sous un lot loué ; quand le serveur le refuse, sa phrase à la place du bouton. Rien à qui n'est
/// pas locataire : lui seul a des lots à rendre.
struct RendreCeLot: View {
    let lot: Int
    let nom: String
    let retours: RetoursDeLots
    @Environment(\.palette) private var palette

    var body: some View {
        if retours.peutRendre(lot) {
            Button { retours.ouvrir(.rendre(lot: lot, nom: nom)) } label: {
                LibelleDeGeste(titre: TextesRetourDeLot.rendre)
            }
            .font(.subheadline.weight(.semibold))
            .tint(palette.danger)
            .gesteEnLigne()
            .accessibilityIdentifier("lot.rendre.\(lot)")
        } else if let refus = retours.refus(lot) {
            Text(verbatim: refus)
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("lot.rendre.refus.\(lot)")
        }
    }
}

/// « 💬 Ajouter un commentaire », sous l'historique d'un bail — terminé compris (`BlocBail.svelte`).
struct CommenterCeBail: View {
    let bail: Int
    let lot: String?
    let retours: RetoursDeLots

    var body: some View {
        Button { retours.ouvrir(.commenter(bail: bail, lot: lot)) } label: {
            LibelleDeGeste(titre: "💬 \(TextesRetourDeLot.commenter)")
        }
        .font(.subheadline.weight(.semibold))
        .gesteEnLigne()
        .accessibilityIdentifier("bail.commenter.\(bail)")
    }
}

/// « 📁 Lots rendus ou retirés, sans bail » (`LotsRendus.svelte`) : aucun bail ne porte ce qui s'y est fait.
struct LotsRendus: View {
    let retours: RetoursDeLots

    var body: some View {
        HistoriquesRanges(
            titre: TextesRetourDeLot.rendus, illisible: TextesRetourDeLot.rendusIllisibles, identifiant: "lots.rendus",
            version: retours.etat.version,
            charger: {
                try await retours.rendus().map {
                    HistoriqueRange(
                        id: $0.cle, titre: $0.lot, precision: $0.locataire.map { "👤 \($0)" },
                        lignes: $0.historique)
                }
            },
            rangee: { LigneDeGeste(geste: $0) })
    }
}

extension View {
    /// La feuille des gestes de retour, posée une fois par écran ; `apres` : relire ce que le geste a changé.
    func gestesDeRetour(_ retours: RetoursDeLots?, apres: @escaping () async -> Void) -> some View {
        modifier(FeuilleDesRetours(retours: retours, apres: apres))
    }
}

private struct FeuilleDesRetours: ViewModifier {
    let retours: RetoursDeLots?
    let apres: () async -> Void

    func body(content: Content) -> some View {
        content.sheet(
            item: Binding(get: { retours?.etat.geste }, set: { retours?.etat.geste = $0 }),
            onDismiss: { retours?.feuilleFermee() },
            content: { geste in
                if let retours {
                    GesteCommenteView(geste: geste, retours: retours) {
                        // Un commentaire ne change ni les baux ni les lots : son historique seul se relit.
                        if !geste.commentaireRequis { Task { await apres() } }
                    }
                    // Avec des motifs, à mi-hauteur, ce qui manque et qui lira le mot tombaient sous le pli.
                    .feuilleACrans(pleine: !geste.motifs.isEmpty)
                }
            })
    }
}
