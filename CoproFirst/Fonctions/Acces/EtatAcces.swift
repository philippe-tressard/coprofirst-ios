// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// L'état de « Mes lots & accès » : ce que la page charge une fois et que ses
/// onglets partagent — les lots du compte, le bail du locataire, les baux gérés.
@MainActor
@Observable
final class EtatAcces {
    enum Phase: Equatable {
        case chargement
        case pret
        /// Non vide = on n'a PAS pu regarder — distinct de « aucun lot » (#816 du site).
        case erreur(String)
    }

    var phase = Phase.chargement
    var lots: [LotDuCompte] = []
    /// Le bail du locataire d'une résidence sous le contrat 4.5.0 ; au-dessus, tous les siens (`locations`).
    var bail: BailDuLocataire?
    var locations = LocationsLues.nonServies
    var baux: [Bail] = []
    /// Une lecture de ses baux a abouti : avant, aucun lot ne se dit « vacant » (#818).
    private(set) var bauxLus = false
    /// La phrase de la lecture refusée, tant que rien n'a été lu.
    private(set) var echecDesBaux: String?
    /// Les badges sous chacun de ses baux (#756), qu'il remet et reprend (#770).
    let badges = BadgesDesBaux()
    /// Les lots qu'il rend, ou dont il retire un locataire, et ses commentaires sous un bail (#820).
    let retours = EtatDesRetours()
    var droits = DroitsAcces(nil)
    /// La résidence sert la fiche de la personne connectée (#792) : sans elle, pas d'onglet.
    var ficheServie = false
    /// Une phrase brève après un geste (le « toast » du site) : seul l'avis la lit.
    let avis = AvisDuGeste()

    var bauxActifs: [Bail] { baux.enCours }

    /// Les onglets que ce compte ouvre (`OngletsDuSite.ouverts`), et « Gestion
    /// locative » masquée à qui ne la gère pas : ce masquage dépend des DONNÉES (des
    /// baux), seul l'écran le sait (`masques` de `BarreOnglets`, page `mon-lot`).
    var onglets: [OngletDuSite] {
        OngletsDuSite.ouverts(page: "mon-lot", droits: droits.onglet).filter {
            ($0.id != "location" || droits.voitLocation(bauxTermines: baux.termines.count))
                && ($0.id != "fiche" || ficheServie)
        }
    }

    func charger(_ installation: Installation, avec service: any ServiceAcces, droits: DroitsAcces) async {
        self.droits = droits
        ficheServie = installation.sert(.maFiche)
        retours.relireLesRendus()
        if lots.isEmpty { phase = .chargement }
        async let lus = service.mesLots(installation)
        // Le bail et les baux ne bloquent pas l'écran : le site les toaste à part.
        if droits.locataire { await relireSesLocations(installation, avec: service) }
        if droits.coproprietaire { await relireBaux(installation, avec: service) }
        do {
            lots = try await lus
            phase = .pret
        } catch {
            phase = .erreur(ErreurService.depuis(error).phrase)
        }
        await relireLesBadges(installation, avec: service)
    }

    /// Tous ses baux quand la résidence les sert (#767), son bail sinon. Un échec garde ce qui était lu, et se dit
    /// quand rien ne l'était : jamais « Aucun bail actif » pour une lecture qui n'a pas abouti.
    private func relireSesLocations(_ installation: Installation, avec service: any ServiceAcces) async {
        guard installation.sert(.historiqueDuBail), let service = service as? any ServiceHistoriqueDuBail else {
            do {
                bail = try await service.monBail(installation)
                locations = .nonServies
            } catch {
                if !Task.isCancelled, bail == nil { locations = .illisibles(ErreurService.depuis(error).phrase) }
            }
            return
        }
        do {
            locations = .lues(try await service.mesLocations(installation))
        } catch {
            if Task.isCancelled { return }
            if case .lues = locations { return }
            locations = .illisibles(ErreurService.depuis(error).phrase)
        }
    }

    func relireLesBadges(_ installation: Installation, avec service: any ServiceAcces) async {
        guard !bauxActifs.isEmpty else { return }
        await badges.relire(service as? any ServiceAccesDuBail, vusPar: .bailleur, dans: installation)
    }

    /// Les baux de CE compte (`lireBaux` de `mon-lot`) : les siens, s'il est copropriétaire — le
    /// conseil compris, qui tient ceux de la résidence en Espace CS › Baux (#744, coprofirst#3918).
    /// Un échec garde la liste d'avant, et se dit quand rien n'avait été lu : jamais « Vacant » pour une
    /// lecture qui n'a pas abouti.
    func relireBaux(_ installation: Installation, avec service: any ServiceAcces) async {
        guard droits.coproprietaire else { return }
        do {
            baux = try await service.baux(installation, tous: false)
            bauxLus = true
            echecDesBaux = nil
        } catch {
            if !Task.isCancelled, !bauxLus { echecDesBaux = ErreurService.depuis(error).phrase }
        }
    }

    func annoncer(_ texte: String) { avis.dire(texte) }
}
